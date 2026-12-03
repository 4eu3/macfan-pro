import Foundation
import Darwin
import SystemConfiguration

private let socketPath = ProcessInfo.processInfo.environment["MACFANPRO_SOCKET"] ?? "/var/run/com.macfanpro.helper.sock"
private let helperVersion = "1.0.0"

struct CommandFailure: Error {
    let message: String
}

struct FanInfo: Identifiable, Equatable {
    let index: Int
    let name: String
    var actualRPM: Double
    var targetRPM: Double
    var minRPM: Double
    var maxRPM: Double
    var isManual: Bool
    var id: Int { index }
}

private func logMessage(_ message: String) {
    let formatter = ISO8601DateFormatter()
    let line = "[\(formatter.string(from: Date()))] \(message)\n"
    if let data = line.data(using: .utf8) {
        FileHandle.standardError.write(data)
    }
}

private func consoleUserUID() -> uid_t? {
    var uid: uid_t = 0
    if let user = SCDynamicStoreCopyConsoleUser(nil, &uid, nil) as String?, !user.isEmpty, user != "loginwindow" {
        return uid
    }
    return nil
}

private func fanDictionary(_ fan: FanInfo) -> [String: Any] {
    [
        "index": fan.index,
        "name": fan.name,
        "actual": fan.actualRPM,
        "target": fan.targetRPM,
        "min": fan.minRPM,
        "max": fan.maxRPM,
        "manual": fan.isManual
    ]
}

final class FanHelperServer {
    private let smc = SMC.shared
    private let lock = NSLock()
    private var lastContact = Date()
    private var manualActive = false

    func run() -> Never {
        guard smc.open() else {
            logMessage("Could not open AppleSMC")
            exit(1)
        }
        logMessage("MacFanPro helper \(helperVersion) starting (console uid: \(consoleUserUID().map(String.init) ?? "unknown"))")
        unlink(socketPath)

        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else {
            logMessage("socket() failed: \(String(cString: strerror(errno)))")
            exit(1)
        }

        var reuse: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &reuse, socklen_t(MemoryLayout<Int32>.size))

        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        socketPath.withCString { source in
            withUnsafeMutablePointer(to: &address.sun_path.0) { destination in
                _ = strcpy(destination, source)
            }
        }
        let addressSize = socklen_t(MemoryLayout<sockaddr_un>.size)
        let bindResult = withUnsafePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockaddrPointer in
                bind(fd, sockaddrPointer, addressSize)
            }
        }
        guard bindResult == 0 else {
            logMessage("bind() failed: \(String(cString: strerror(errno)))")
            exit(1)
        }
        chmod(socketPath, 0o666)
        guard listen(fd, 16) == 0 else {
            logMessage("listen() failed: \(String(cString: strerror(errno)))")
            exit(1)
        }

        startWatchdog()
        logMessage("Listening on \(socketPath)")

        while true {
            let client = accept(fd, nil, nil)
            if client < 0 { continue }
            handleClient(client)
            close(client)
        }
    }

    private func startWatchdog() {
        let thread = Thread { [weak self] in
            while true {
                Thread.sleep(forTimeInterval: 2)
                self?.watchdogTick()
            }
        }
        thread.name = "MacFanPro helper watchdog"
        thread.start()
    }

    private func watchdogTick() {
        lock.lock()
        let isManual = manualActive
        let last = lastContact
        lock.unlock()
        guard isManual, Date().timeIntervalSince(last) > 15 else { return }
        logMessage("No heartbeat for 15 seconds; returning fans to system control")
        restoreAuto()
    }

    private func handleClient(_ client: Int32) {
        var peerUID: uid_t = 0
        var peerGID: gid_t = 0
        if getpeereid(client, &peerUID, &peerGID) == 0 {
            if let console = consoleUserUID(), peerUID != console && peerUID != 0 {
                logMessage("Rejected connection from uid \(peerUID)")
                sendResponse(client, ["ok": false, "error": "Connection is only available to the console user."])
                return
            }
        }

        guard let request = readRequest(client),
              let object = try? JSONSerialization.jsonObject(with: request) as? [String: Any],
              let command = object["command"] as? String else {
            sendResponse(client, ["ok": false, "error": "Invalid request."])
            return
        }

        lock.lock()
        lastContact = Date()
        lock.unlock()

        switch command {
        case "ping":
            sendResponse(client, [
                "ok": true,
                "version": helperVersion,
                "pid": ProcessInfo.processInfo.processIdentifier,
                "uid": getuid()
            ])
        case "heartbeat":
            sendResponse(client, ["ok": true])
        case "status":
            let fans = smc.fans().map(fanDictionary)
            sendResponse(client, ["ok": true, "fans": fans])
        case "setFan":
            guard let fanIndex = object["fan"] as? Int,
                  let requested = object["rpm"] as? NSNumber else {
                sendResponse(client, ["ok": false, "error": "Missing fan or rpm."])
                return
            }
            let result = setFan(index: fanIndex, requestedRPM: requested.doubleValue)
            switch result {
            case .success(let fan):
                sendResponse(client, ["ok": true, "fan": fanDictionary(fan)])
            case .failure(let error):
                sendResponse(client, ["ok": false, "error": error.message])
            }
        case "setAuto":
            guard let fanIndex = object["fan"] as? Int else {
                sendResponse(client, ["ok": false, "error": "Missing fan."])
                return
            }
            let result = setAuto(index: fanIndex)
            switch result {
            case .success(let fan):
                sendResponse(client, ["ok": true, "fan": fanDictionary(fan)])
            case .failure(let error):
                sendResponse(client, ["ok": false, "error": error.message])
            }
        case "setMax":
            guard let fanIndex = object["fan"] as? Int else {
                sendResponse(client, ["ok": false, "error": "Missing fan."])
                return
            }
            let current = smc.fans().first(where: { $0.index == fanIndex })
            let result = setFan(index: fanIndex, requestedRPM: current?.maxRPM ?? 6000)
            switch result {
            case .success(let fan):
                sendResponse(client, ["ok": true, "fan": fanDictionary(fan)])
            case .failure(let error):
                sendResponse(client, ["ok": false, "error": error.message])
            }
        case "restoreAuto":
            restoreAuto()
            sendResponse(client, ["ok": true])
        default:
            sendResponse(client, ["ok": false, "error": "Unknown command."])
        }
    }

    private func readRequest(_ client: Int32) -> Data? {
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while data.count < 8192 {
            let count = recv(client, &buffer, buffer.count, 0)
            if count <= 0 { break }
            data.append(buffer, count: count)
            if buffer.prefix(count).contains(0x0A) { break }
        }
        guard !data.isEmpty else { return nil }
        if let newline = data.firstIndex(of: 0x0A) {
            return Data(data.prefix(upTo: newline))
        }
        return data
    }

    private func sendResponse(_ client: Int32, _ response: [String: Any]) {
        guard var data = try? JSONSerialization.data(withJSONObject: response) else { return }
        data.append(0x0A)
        var sent = 0
        while sent < data.count {
            let result = data.withUnsafeBytes { buffer -> Int in
                guard let base = buffer.baseAddress else { return -1 }
                return send(client, base.advanced(by: sent), data.count - sent, 0)
            }
            if result <= 0 { break }
            sent += result
        }
    }

    private func setFan(index: Int, requestedRPM: Double) -> Result<FanInfo, CommandFailure> {
        guard let current = smc.fans().first(where: { $0.index == index }) else {
            return .failure(CommandFailure(message: "Fan \(index) was not found."))
        }
        let rpm = min(max(requestedRPM, current.minRPM), current.maxRPM)
        let prefix = "F\(index)"
        let modeResult = smc.writeUInt8(prefix + "Md", 1)
        guard modeResult == 0 else {
            return .failure(CommandFailure(message: "Could not enable manual fan mode (SMC error \(modeResult))."))
        }
        let targetResult = smc.writeFloat(prefix + "Tg", rpm)
        guard targetResult == 0 else {
            _ = smc.writeUInt8(prefix + "Md", 0)
            return .failure(CommandFailure(message: "Could not set fan speed (SMC error \(targetResult))."))
        }
        lock.lock()
        manualActive = true
        lastContact = Date()
        lock.unlock()

        // The fan firmware on M4 Macs applies SMC writes asynchronously. A
        // read immediately after the write still returns the old value, so
        // poll for the new target instead of reporting a false failure.
        var updated = current
        for _ in 0..<8 {
            usleep(200_000)
            if let reading = smc.fans().first(where: { $0.index == index }) {
                updated = reading
                if reading.isManual && abs(reading.targetRPM - rpm) < 100 {
                    logMessage("Fan \(index) target set to \(Int(rpm)) RPM")
                    return .success(reading)
                }
            }
        }
        if updated.isManual {
            // The mode switch was accepted; the target may simply still be
            // settling. Keep the command as successful so the app can show
            // live RPM and retry if needed.
            logMessage("Fan \(index) accepted target \(Int(rpm)) RPM, readback is still \(Int(updated.targetRPM)) RPM")
            return .success(updated)
        }
        return .failure(CommandFailure(message: "The SMC accepted the fan command but manual mode did not engage."))
    }

    private func setAuto(index: Int) -> Result<FanInfo, CommandFailure> {
        guard smc.fans().contains(where: { $0.index == index }) else {
            return .failure(CommandFailure(message: "Fan \(index) was not found."))
        }
        let result = smc.writeUInt8("F\(index)Md", 0)
        guard result == 0 else {
            return .failure(CommandFailure(message: "Could not enable system fan control (SMC error \(result))."))
        }
        lock.lock()
        manualActive = false
        lock.unlock()
        for _ in 0..<8 {
            usleep(200_000)
            if let reading = smc.fans().first(where: { $0.index == index }), !reading.isManual {
                logMessage("Fan \(index) returned to system control")
                return .success(reading)
            }
        }
        return .failure(CommandFailure(message: "The fan is still in manual mode after the reset request."))
    }

    private func restoreAuto() {
        for fan in smc.fans() where fan.isManual {
            _ = smc.writeUInt8("F\(fan.index)Md", 0)
        }
        lock.lock()
        manualActive = false
        lock.unlock()
    }
}

setvbuf(stdout, nil, _IOLBF, 0)
signal(SIGPIPE, SIG_IGN)
private let server = FanHelperServer()
server.run()

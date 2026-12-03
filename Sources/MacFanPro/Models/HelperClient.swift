import Foundation

enum HelperError: LocalizedError {
    case socketMissing
    case connectionFailed(String)
    case invalidResponse
    case commandFailed(String)

    var errorDescription: String? {
        switch self {
        case .socketMissing:
            return "The fan helper is not installed."
        case .connectionFailed(let message):
            return "Could not connect to the fan helper: \(message)"
        case .invalidResponse:
            return "The fan helper returned an invalid response."
        case .commandFailed(let message):
            return message
        }
    }
}

final class HelperClient {
    static let socketPath = "/var/run/com.macfanpro.helper.sock"

    private let queue = DispatchQueue(label: "com.macfanpro.helper-client")

    var isSocketPresent: Bool {
        FileManager.default.fileExists(atPath: Self.socketPath)
    }

    func ping(completion: @escaping (Bool) -> Void) {
        request(["command": "ping"]) { result in
            switch result {
            case .success(let json): completion(json["ok"] as? Bool ?? false)
            case .failure: completion(false)
            }
        }
    }

    func status(completion: @escaping (Result<[FanInfo], Error>) -> Void) {
        request(["command": "status"]) { result in
            switch result {
            case .success(let json):
                guard let fans = json["fans"] as? [[String: Any]] else {
                    completion(.failure(HelperError.invalidResponse))
                    return
                }
                completion(.success(fans.compactMap(Self.fan(from:))))
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    func setFan(index: Int, rpm: Double, completion: @escaping (Result<FanInfo, Error>) -> Void) {
        request(["command": "setFan", "fan": index, "rpm": rpm]) { result in
            switch result {
            case .success(let json):
                if let fanDict = json["fan"] as? [String: Any], let fan = Self.fan(from: fanDict) {
                    completion(.success(fan))
                } else if let message = json["error"] as? String {
                    completion(.failure(HelperError.commandFailed(message)))
                } else {
                    completion(.failure(HelperError.invalidResponse))
                }
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    func setAuto(index: Int, completion: @escaping (Result<FanInfo, Error>) -> Void) {
        request(["command": "setAuto", "fan": index]) { result in
            switch result {
            case .success(let json):
                if let fanDict = json["fan"] as? [String: Any], let fan = Self.fan(from: fanDict) {
                    completion(.success(fan))
                } else if let message = json["error"] as? String {
                    completion(.failure(HelperError.commandFailed(message)))
                } else {
                    completion(.failure(HelperError.invalidResponse))
                }
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    func heartbeat() {
        request(["command": "heartbeat"]) { _ in }
    }

    func setAutoSynchronously(index: Int) {
        guard isSocketPresent else { return }
        _ = try? synchronousRequest(["command": "setAuto", "fan": index])
    }

    func restoreAuto(fans: [FanInfo], completion: (() -> Void)? = nil) {
        guard !fans.isEmpty else {
            completion?()
            return
        }
        let group = DispatchGroup()
        for fan in fans {
            group.enter()
            setAuto(index: fan.index) { _ in group.leave() }
        }
        group.notify(queue: .main) { completion?() }
    }

    private func request(_ payload: [String: Any], completion: @escaping (Result<[String: Any], Error>) -> Void) {
        queue.async {
            do {
                let response = try self.synchronousRequest(payload)
                DispatchQueue.main.async { completion(.success(response)) }
            } catch {
                DispatchQueue.main.async { completion(.failure(error)) }
            }
        }
    }

    private func synchronousRequest(_ payload: [String: Any]) throws -> [String: Any] {
        guard isSocketPresent else { throw HelperError.socketMissing }
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { throw HelperError.connectionFailed(String(cString: strerror(errno))) }
        defer { close(fd) }

        var timeout = timeval(tv_sec: 5, tv_usec: 0)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))

        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)

        Self.socketPath.withCString { source in
            withUnsafeMutablePointer(to: &address.sun_path.0) { destination in
                _ = strcpy(destination, source)
            }
        }
        let addressLength = socklen_t(MemoryLayout<sockaddr_un>.size)
        let connectResult = withUnsafePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockaddrPointer in
                connect(fd, sockaddrPointer, addressLength)
            }
        }
        guard connectResult == 0 else {
            throw HelperError.connectionFailed(String(cString: strerror(errno)))
        }

        let data = try JSONSerialization.data(withJSONObject: payload)
        var message = data
        message.append(0x0A)
        let wrote = message.withUnsafeBytes { buffer -> Int in
            guard let base = buffer.baseAddress else { return -1 }
            return send(fd, base, buffer.count, 0)
        }
        guard wrote == message.count else {
            throw HelperError.connectionFailed("Could not write to the fan helper")
        }

        var response = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while response.count < 65536 {
            let count = recv(fd, &buffer, buffer.count, 0)
            if count <= 0 { break }
            response.append(buffer, count: count)
            if buffer.prefix(count).contains(0x0A) { break }
        }
        let trimmed = response.split(separator: 0x0A, maxSplits: 1, omittingEmptySubsequences: true).first ?? Data()
        guard !trimmed.isEmpty,
              let json = try JSONSerialization.jsonObject(with: Data(trimmed)) as? [String: Any] else {
            throw HelperError.invalidResponse
        }
        if let ok = json["ok"] as? Bool, ok == false {
            if let message = json["error"] as? String { throw HelperError.commandFailed(message) }
            throw HelperError.commandFailed("The fan helper rejected the command.")
        }
        return json
    }

    private static func fan(from json: [String: Any]) -> FanInfo? {
        guard let index = json["index"] as? Int else { return nil }
        let name = json["name"] as? String ?? (index == 0 ? "Main Fan" : "Fan \(index + 1)")
        return FanInfo(
            index: index,
            name: name,
            actualRPM: (json["actual"] as? NSNumber)?.doubleValue ?? 0,
            targetRPM: (json["target"] as? NSNumber)?.doubleValue ?? 0,
            minRPM: (json["min"] as? NSNumber)?.doubleValue ?? 1000,
            maxRPM: (json["max"] as? NSNumber)?.doubleValue ?? 6000,
            isManual: (json["manual"] as? Bool) ?? ((json["manual"] as? NSNumber)?.boolValue ?? false)
        )
    }
}

final class HelperInstaller {
    static let helperLabel = "com.macfanpro.helper"
    static let daemonPlistPath = "/Library/LaunchDaemons/com.macfanpro.helper.plist"
    static let helperPath = "/Library/PrivilegedHelperTools/com.macfanpro.helper"

    var isInstalled: Bool {
        FileManager.default.fileExists(atPath: Self.daemonPlistPath) &&
        FileManager.default.fileExists(atPath: Self.helperPath)
    }

    var installScriptPath: String? {
        if let path = Bundle.main.path(forResource: "install-helper", ofType: "sh") { return path }
        let local = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Resources/install-helper.sh").path
        return FileManager.default.fileExists(atPath: local) ? local : nil
    }

    var uninstallScriptPath: String? {
        if let path = Bundle.main.path(forResource: "uninstall-helper", ofType: "sh") { return path }
        let local = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Resources/uninstall-helper.sh").path
        return FileManager.default.fileExists(atPath: local) ? local : nil
    }

    func install(completion: @escaping (Result<Void, Error>) -> Void) {
        runScript(path: installScriptPath, completion: completion)
    }

    func uninstall(completion: @escaping (Result<Void, Error>) -> Void) {
        runScript(path: uninstallScriptPath, completion: completion)
    }

    private func runScript(path: String?, completion: @escaping (Result<Void, Error>) -> Void) {
        guard let path = path else {
            completion(.failure(HelperError.commandFailed("The helper installation script could not be found.")))
            return
        }
        DispatchQueue.global(qos: .userInitiated).async {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            let escapedPath = path.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
            let script = "do shell script \"\\\"\(escapedPath)\\\"\" with administrator privileges"
            process.arguments = ["-e", script]
            let outputPipe = Pipe()
            let errorPipe = Pipe()
            process.standardOutput = outputPipe
            process.standardError = errorPipe
            do {
                try process.run()
                process.waitUntilExit()
                let output = String(data: outputPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
                let errorOutput = String(data: errorPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
                DispatchQueue.main.async {
                    if process.terminationStatus == 0 {
                        completion(.success(()))
                    } else {
                        let message = errorOutput.isEmpty ? output : errorOutput
                        completion(.failure(HelperError.commandFailed(message.isEmpty ? "The fan helper could not be installed." : message)))
                    }
                }
            } catch {
                DispatchQueue.main.async { completion(.failure(error)) }
            }
        }
    }
}

import Foundation

final class CSVLogger {
    private let settings: AppSettings
    private let queue = DispatchQueue(label: "com.macfanpro.csv-logger")
    private var fileURL: URL?
    private var fileHandle: FileHandle?
    private var headerWritten = false
    private var sessionStarted = false
    private let formatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    init(settings: AppSettings) {
        self.settings = settings
    }

    func startSession() {
        guard settings.loggingEnabled else { return }
        queue.async {
            self.sessionStarted = true
            self.rotateIfNeeded(forceNew: self.settings.logFileMode == .appStartup)
            self.ensureHeader()
        }
    }

    func stop() {
        queue.sync {
            try? self.fileHandle?.close()
            self.fileHandle = nil
        }
    }

    func log(readings: [SensorReading], fans: [FanInfo], metrics: Metrics) {
        guard settings.loggingEnabled else { return }
        let tempEnabled = settings.logTemperatures
        let fanEnabled = settings.logFanSpeeds
        guard tempEnabled || fanEnabled else { return }
        let now = Date()
        let timestamp = formatter.string(from: now)
        let sensorString = tempEnabled
            ? readings.map { "\($0.id)=\(String(format: "%.1f", $0.celsius))" }.joined(separator: "|")
            : ""
        let fanString = fanEnabled
            ? fans.map { "\($0.index)=\(String(format: "%.0f", $0.actualRPM))/\(String(format: "%.0f", $0.targetRPM))" }.joined(separator: "|")
            : ""
        let cpu = metrics.highestCPU.map { String(format: "%.1f", $0) } ?? ""
        let gpu = metrics.highestGPU.map { String(format: "%.1f", $0) } ?? ""
        let row = [timestamp, "sample", cpu, gpu, sensorString, fanString]
            .map(csvEscape)
            .joined(separator: ",") + "\n"

        queue.async {
            guard self.settings.loggingEnabled else { return }
            self.rotateIfNeeded(forceNew: false, date: now)
            self.ensureHeader()
            self.write(row)
        }
    }

    func event(_ message: String) {
        guard settings.loggingEnabled, settings.logNotifications else { return }
        let timestamp = formatter.string(from: Date())
        let row = [timestamp, "event", message, "", "", ""].map(csvEscape).joined(separator: ",") + "\n"
        queue.async {
            self.rotateIfNeeded(forceNew: false)
            self.ensureHeader()
            self.write(row)
        }
    }

    func currentFileURL() -> URL {
        queue.sync {
            if let fileURL { return fileURL }
            return self.makeURL(for: Date(), forceNew: false)
        }
    }

    private func rotateIfNeeded(forceNew: Bool, date: Date = Date()) {
        let shouldRotate: Bool
        if fileURL == nil {
            shouldRotate = true
        } else if forceNew {
            shouldRotate = true
        } else if settings.logFileMode == .midnight {
            let newURL = makeURL(for: date, forceNew: false)
            shouldRotate = newURL.path != fileURL?.path
        } else {
            shouldRotate = false
        }
        guard shouldRotate else { return }
        try? fileHandle?.close()
        fileHandle = nil
        headerWritten = false
        let url = makeURL(for: date, forceNew: forceNew)
        fileURL = url
        let manager = FileManager.default
        if !manager.fileExists(atPath: url.path) {
            manager.createFile(atPath: url.path, contents: nil)
        }
        fileHandle = try? FileHandle(forWritingTo: url)
        if forceNew {
            fileHandle?.truncateFile(atOffset: 0)
        } else {
            fileHandle?.seekToEndOfFile()
        }
    }

    private func makeURL(for date: Date, forceNew: Bool) -> URL {
        let folder = URL(fileURLWithPath: settings.logFolder, isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let base = "MacFan Pro Log"
        if settings.useISO8601Dates && (settings.logFileMode == .midnight || settings.logFileMode == .appStartup) {
            let dayFormatter = DateFormatter()
            dayFormatter.locale = Locale(identifier: "en_US_POSIX")
            dayFormatter.dateFormat = "yyyy-MM-dd"
            return folder.appendingPathComponent("\(base) \(dayFormatter.string(from: date)).csv")
        }
        return folder.appendingPathComponent("\(base).csv")
    }

    private func ensureHeader() {
        guard let handle = fileHandle, !headerWritten else { return }
        let attributes = try? FileManager.default.attributesOfItem(atPath: fileURL?.path ?? "")
        let size = (attributes?[.size] as? NSNumber)?.intValue ?? 0
        if size == 0 {
            let header = "timestamp,type,cpu_highest_c,gpu_highest_c,sensors,fans\n"
            if let data = header.data(using: .utf8) { handle.write(data) }
        }
        headerWritten = true
    }

    private func write(_ string: String) {
        guard let data = string.data(using: .utf8) else { return }
        fileHandle?.write(data)
    }

    private func csvEscape(_ value: String) -> String {
        guard value.contains(",") || value.contains("\"") || value.contains("\n") else { return value }
        return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}

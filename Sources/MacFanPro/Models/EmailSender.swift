import Foundation

final class EmailSender {
    struct Configuration {
        let server: String
        let port: Int
        let username: String
        let password: String
        let useAuthentication: Bool
        let encryption: SMTPEncryption
        let recipient: String
    }

    func send(subject: String, body: String, configuration: Configuration, completion: @escaping (Result<Void, Error>) -> Void) {
        guard !configuration.server.isEmpty, !configuration.recipient.isEmpty else {
            completion(.failure(HelperError.commandFailed("Enter an outgoing mail server and a recipient.")))
            return
        }
        let port = configuration.port > 0 ? configuration.port : (configuration.encryption == .ssl ? 465 : 25)
        let sender = configuration.username.isEmpty ? "macfanpro@localhost" : configuration.username
        let dateFormatter = RFC2822DateFormatter()
        let message = """
        From: \(sender)
        To: \(configuration.recipient)
        Subject: \(subject)
        Date: \(dateFormatter.string(from: Date()))
        MIME-Version: 1.0
        Content-Type: text/plain; charset=UTF-8

        \(body)
        """

        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let directory = FileManager.default.temporaryDirectory.appendingPathComponent("MacFanPro-\(UUID().uuidString)")
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
                defer { try? FileManager.default.removeItem(at: directory) }

                let messageURL = directory.appendingPathComponent("message.txt")
                let configURL = directory.appendingPathComponent("curl.cfg")
                try message.write(to: messageURL, atomically: true, encoding: .utf8)

                let scheme: String
                switch configuration.encryption {
                case .ssl: scheme = "smtps"
                case .none, .starttls: scheme = "smtp"
                }
                var configLines: [String] = [
                    "url = \"\(scheme)://\(configuration.server):\(port)\"",
                    "mail-from = \"\(sender)\"",
                    "mail-rcpt = \"\(configuration.recipient)\"",
                    "upload-file = \"\(messageURL.path)\"",
                    "silent",
                    "show-error"
                ]
                if configuration.useAuthentication && !configuration.username.isEmpty {
                    let escapedUser = configuration.username.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
                    let escapedPassword = configuration.password.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
                    configLines.append("user = \"\(escapedUser):\(escapedPassword)\"")
                }
                if configuration.encryption == .starttls {
                    configLines.append("ssl-reqd")
                }
                try configLines.joined(separator: "\n").write(to: configURL, atomically: true, encoding: .utf8)
                try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: configURL.path)

                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/curl")
                process.arguments = ["--config", configURL.path]
                let errorPipe = Pipe()
                process.standardError = errorPipe
                process.standardOutput = Pipe()
                try process.run()
                process.waitUntilExit()
                let errorData = errorPipe.fileHandleForReading.readDataToEndOfFile()
                let errorText = String(data: errorData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                DispatchQueue.main.async {
                    if process.terminationStatus == 0 {
                        completion(.success(()))
                    } else {
                        completion(.failure(HelperError.commandFailed(errorText.isEmpty ? "curl could not send the message (exit \(process.terminationStatus))." : errorText)))
                    }
                }
            } catch {
                DispatchQueue.main.async { completion(.failure(error)) }
            }
        }
    }
}

private final class RFC2822DateFormatter {
    func string(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss Z"
        return formatter.string(from: date)
    }
}

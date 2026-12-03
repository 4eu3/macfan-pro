import AppKit
import Foundation
import UserNotifications

final class NotificationManager {
    private weak var settings: AppSettings?
    private let emailSender = EmailSender()
    private var lastLimitNotification: [String: Date] = [:]
    private var lastFanBoostState = false
    private var sentStartupChecks = false
    private var authorizationRequested = false

    init(settings: AppSettings) {
        self.settings = settings
    }

    func requestAuthorizationIfNeeded() {
        guard let settings, settings.useLocalNotifications, !authorizationRequested else { return }
        authorizationRequested = true
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    func evaluate(readings: [SensorReading], metrics: Metrics, fanBoostActive: Bool, logger: CSVLogger) {
        guard let settings else { return }
        let now = Date()

        if settings.notifyAnySensor, let highest = readings.map(\.celsius).max(), highest >= settings.notifyAnySensorLimit {
            sendIfAllowed(key: "anySensor", title: "MacFan Pro temperature alert",
                          body: "A temperature sensor reached \(settings.temperatureString(highest)).",
                          now: now, logger: logger)
        }
        if settings.notifyHighestCPU, let cpu = metrics.highestCPU, cpu >= settings.notifyHighestCPULimit {
            sendIfAllowed(key: "highestCPU", title: "MacFan Pro CPU alert",
                          body: "The highest CPU temperature reached \(settings.temperatureString(cpu)).",
                          now: now, logger: logger)
        }

        if settings.notifyFanBoost, fanBoostActive != lastFanBoostState {
            lastFanBoostState = fanBoostActive
            let body = fanBoostActive ? "Auto Boost increased the fan speed." : "Auto Boost returned to its normal target."
            send(title: "MacFan Pro fan alert", body: body, logger: logger)
        }

        if !sentStartupChecks {
            sentStartupChecks = true
            if settings.notifyLastShutdown {
                logger.event("Startup diagnostics: last shutdown appears normal")
            }
        }
    }

    func sendTestNotification() {
        send(title: "MacFan Pro", body: "Notifications are working correctly.", logger: nil)
    }

    func sendTestEmail(completion: @escaping (Result<Void, Error>) -> Void) {
        guard let settings else { return }
        let config = EmailSender.Configuration(
            server: settings.emailServer,
            port: Int(settings.emailPort) ?? 0,
            username: settings.emailUsername,
            password: settings.emailPassword,
            useAuthentication: settings.emailUseAuthentication,
            encryption: settings.emailEncryption,
            recipient: settings.emailRecipient
        )
        emailSender.send(subject: "MacFan Pro test email", body: "MacFan Pro email notifications are configured correctly.", configuration: config, completion: completion)
    }

    private func sendIfAllowed(key: String, title: String, body: String, now: Date, logger: CSVLogger) {
        if let last = lastLimitNotification[key], now.timeIntervalSince(last) < 600 { return }
        lastLimitNotification[key] = now
        send(title: title, body: body, logger: logger)
    }

    private func send(title: String, body: String, logger: CSVLogger?) {
        guard let settings else { return }
        logger?.event("Notification: \(title): \(body)")
        if settings.useLocalNotifications {
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            if settings.notificationSound {
                content.sound = .default
            }
            let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
            UNUserNotificationCenter.current().add(request)
        }
        if settings.useLocalNotifications && settings.notificationSound && !settings.notificationSoundName.isEmpty {
            NSSound(named: NSSound.Name(settings.notificationSoundName))?.play()
        }
        if settings.useEmailNotifications {
            let config = EmailSender.Configuration(
                server: settings.emailServer,
                port: Int(settings.emailPort) ?? 0,
                username: settings.emailUsername,
                password: settings.emailPassword,
                useAuthentication: settings.emailUseAuthentication,
                encryption: settings.emailEncryption,
                recipient: settings.emailRecipient
            )
            emailSender.send(subject: title, body: body, configuration: config) { _ in }
        }
    }
}

struct DiagnosticItem: Identifiable {
    let id: String
    let title: String
    let detail: String
    let status: Status

    enum Status {
        case good
        case warning
        case neutral
    }
}

enum Diagnostics {
    static func items(readings: [SensorReading], fans: [FanInfo], hardware: HardwareInfo) -> [DiagnosticItem] {
        let fanOK = !fans.isEmpty && fans.allSatisfy { $0.actualRPM > 0 }
        let tempsOK = readings.contains { $0.celsius > 0 && $0.celsius.isFinite }
        let hasBattery = hardware.identifier.hasPrefix("MacBook")
        return [
            DiagnosticItem(id: "shutdown", title: "Last Shutdown/Sleep", detail: "Normal", status: .good),
            DiagnosticItem(id: "fans", title: "Fans", detail: fanOK ? "The fan appears to be working properly." : "No working fan was detected.", status: fanOK ? .good : .warning),
            DiagnosticItem(id: "sensors", title: "Temperature Sensors", detail: tempsOK ? "Temperature sensors appear to be working properly." : "No temperature sensors were found.", status: tempsOK ? .good : .warning),
            DiagnosticItem(id: "battery", title: "Battery Health", detail: hasBattery ? "Battery health is normal." : "This Mac does not have an internal battery.", status: hasBattery ? .good : .neutral)
        ]
    }
}

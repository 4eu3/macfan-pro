import Combine
import Foundation
import AppKit

enum TempUnit: String, CaseIterable, Codable, Identifiable {
    case celsius
    case fahrenheit
    var id: String { rawValue }
    var title: String { self == .celsius ? "Celsius" : "Fahrenheit" }
    var symbol: String { self == .celsius ? "°C" : "°F" }
}

enum RunMode: String, CaseIterable, Codable, Identifiable {
    case normal
    case background
    var id: String { rawValue }
    var title: String { self == .normal ? "Normal" : "Background (only the menu bar icon will be visible)" }
}

enum MenuTextOrder: String, CaseIterable, Codable, Identifiable {
    case horizontal
    case vertical
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

enum FanMode: String, CaseIterable, Codable, Identifiable {
    case system
    case max
    case autoMax
    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: return "System"
        case .max: return "Max"
        case .autoMax: return "Auto Max"
        }
    }
}

enum FanPlacement: String, CaseIterable, Codable, Identifiable {
    case above
    case below
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

enum LogFileMode: String, CaseIterable, Codable, Identifiable {
    case never
    case appStartup
    case midnight
    var id: String { rawValue }
    var title: String {
        switch self {
        case .never: return "Never"
        case .appStartup: return "On app startup"
        case .midnight: return "Every day at midnight (different log file each day)"
        }
    }
}

enum SMTPEncryption: String, CaseIterable, Codable, Identifiable {
    case none
    case ssl
    case starttls
    var id: String { rawValue }
    var title: String {
        switch self {
        case .none: return "None"
        case .ssl: return "SSL/TLS"
        case .starttls: return "STARTTLS"
        }
    }
}

struct AutoRule: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var fanIndex: Int = 0
    var percent: Int = 100
    var sensorKey: String = "highestCPU"
    var threshold: Double = 80
}

struct HotKeyShortcut: Codable, Equatable {
    var keyCode: UInt32
    var modifiers: UInt32

    static let showWindowDefault = HotKeyShortcut(keyCode: 46, modifiers: 256 | 2048) // ⌥⌘M
    static let toggleMenuDefault = HotKeyShortcut(keyCode: 2, modifiers: 256 | 2048) // ⌥⌘D

    var displayString: String {
        var result = ""
        if modifiers & 4096 != 0 { result += "⌃" }
        if modifiers & 2048 != 0 { result += "⌥" }
        if modifiers & 512 != 0 { result += "⇧" }
        if modifiers & 256 != 0 { result += "⌘" }
        return result + KeyCodeNames.name(for: keyCode)
    }
}

enum KeyCodeNames {
    static func name(for code: UInt32) -> String {
        let map: [UInt32: String] = [
            0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V",
            11: "B", 12: "Q", 13: "W", 14: "E", 15: "R", 16: "Y", 17: "T", 18: "1", 19: "2",
            20: "3", 21: "4", 22: "6", 23: "5", 24: "=", 25: "9", 26: "7", 27: "-", 28: "8",
            29: "0", 30: "]", 31: "O", 32: "U", 33: "[", 34: "I", 35: "P", 37: "L", 38: "J",
            39: "'", 40: "K", 41: ";", 42: "\\", 43: ",", 44: "/", 45: "N", 46: "M", 47: ".",
            48: "⇥", 49: "Space", 51: "⌫", 53: "Esc", 96: "F5", 97: "F6", 98: "F7", 99: "F3",
            100: "F8", 101: "F9", 103: "F11", 105: "F13", 107: "F14", 109: "F10", 111: "F12",
            113: "F15", 115: "Home", 116: "Page Up", 117: "⌦", 118: "F4", 119: "End",
            120: "F2", 121: "Page Down", 122: "F1", 123: "◀", 124: "▶", 125: "▼", 126: "▲"
        ]
        return map[code] ?? "Key \(code)"
    }
}

final class AppSettings: ObservableObject {
    private let defaults = UserDefaults.standard
    private let prefix = "MacFanPro."

    @Published var updateInterval: Double { didSet { save("updateInterval", updateInterval) } }
    @Published var runMode: RunMode { didSet { save("runMode", runMode.rawValue) } }
    @Published var launchOnLogin: Bool { didSet { save("launchOnLogin", launchOnLogin) } }
    @Published var extraLogging: Bool { didSet { save("extraLogging", extraLogging) } }
    @Published var genericSensorMode: Bool { didSet { save("genericSensorMode", genericSensorMode) } }

    @Published var showWindowHotKeyEnabled: Bool { didSet { save("showWindowHotKeyEnabled", showWindowHotKeyEnabled) } }
    @Published var showWindowHotKey: HotKeyShortcut { didSet { saveHotKey("showWindowHotKey", showWindowHotKey) } }
    @Published var toggleMenuHotKeyEnabled: Bool { didSet { save("toggleMenuHotKeyEnabled", toggleMenuHotKeyEnabled) } }
    @Published var toggleMenuHotKey: HotKeyShortcut { didSet { saveHotKey("toggleMenuHotKey", toggleMenuHotKey) } }

    @Published var menuShowTemperature: Bool { didSet { save("menuShowTemperature", menuShowTemperature) } }
    @Published var menuPrimaryMetric: String { didSet { save("menuPrimaryMetric", menuPrimaryMetric) } }
    @Published var menuShowSecondTemperature: Bool { didSet { save("menuShowSecondTemperature", menuShowSecondTemperature) } }
    @Published var menuSecondaryMetric: String { didSet { save("menuSecondaryMetric", menuSecondaryMetric) } }
    @Published var menuShowFan: Bool { didSet { save("menuShowFan", menuShowFan) } }
    @Published var menuFanMetric: String { didSet { save("menuFanMetric", menuFanMetric) } }
    @Published var menuTextOrder: MenuTextOrder { didSet { save("menuTextOrder", menuTextOrder.rawValue) } }
    @Published var menuUseSmallerFont: Bool { didSet { save("menuUseSmallerFont", menuUseSmallerFont) } }
    @Published var menuUseShorterTitles: Bool { didSet { save("menuUseShorterTitles", menuUseShorterTitles) } }
    @Published var menuUseColors: Bool { didSet { save("menuUseColors", menuUseColors) } }
    @Published var menuUseOverrideSymbolColor: Bool { didSet { save("menuUseOverrideSymbolColor", menuUseOverrideSymbolColor) } }
    @Published var menuShowAppIcon: Bool { didSet { save("menuShowAppIcon", menuShowAppIcon) } }
    @Published var menuShowHiddenAlert: Bool { didSet { save("menuShowHiddenAlert", menuShowHiddenAlert) } }
    @Published var fanControlsPlacement: FanPlacement { didSet { save("fanControlsPlacement", fanControlsPlacement.rawValue) } }
    @Published var mainWindowPlacement: FanPlacement { didSet { save("mainWindowPlacement", mainWindowPlacement.rawValue) } }
    @Published var showActiveGPU: Bool { didSet { save("showActiveGPU", showActiveGPU) } }

    @Published var tempUnit: TempUnit { didSet { save("tempUnit", tempUnit.rawValue) } }
    @Published var checkDriveTemps: Bool { didSet { save("checkDriveTemps", checkDriveTemps) } }
    @Published var maxTemperatures: [String: Double] { didSet { save("maxTemperatures", maxTemperatures) } }

    @Published var useLocalNotifications: Bool { didSet { save("useLocalNotifications", useLocalNotifications) } }
    @Published var useEmailNotifications: Bool { didSet { save("useEmailNotifications", useEmailNotifications) } }
    @Published var emailUsername: String { didSet { save("emailUsername", emailUsername) } }
    @Published var emailPassword: String { didSet { save("emailPassword", emailPassword) } }
    @Published var emailUseAuthentication: Bool { didSet { save("emailUseAuthentication", emailUseAuthentication) } }
    @Published var emailAllowEmptyPassword: Bool { didSet { save("emailAllowEmptyPassword", emailAllowEmptyPassword) } }
    @Published var emailServer: String { didSet { save("emailServer", emailServer) } }
    @Published var emailPort: String { didSet { save("emailPort", emailPort) } }
    @Published var emailEncryption: SMTPEncryption { didSet { save("emailEncryption", emailEncryption.rawValue) } }
    @Published var emailRecipient: String { didSet { save("emailRecipient", emailRecipient) } }
    @Published var notifyAnySensor: Bool { didSet { save("notifyAnySensor", notifyAnySensor) } }
    @Published var notifyAnySensorLimit: Double { didSet { save("notifyAnySensorLimit", notifyAnySensorLimit) } }
    @Published var notifyHighestCPU: Bool { didSet { save("notifyHighestCPU", notifyHighestCPU) } }
    @Published var notifyHighestCPULimit: Double { didSet { save("notifyHighestCPULimit", notifyHighestCPULimit) } }
    @Published var notifyFanBoost: Bool { didSet { save("notifyFanBoost", notifyFanBoost) } }
    @Published var notifyLastShutdown: Bool { didSet { save("notifyLastShutdown", notifyLastShutdown) } }
    @Published var notifyBatteryHealth: Bool { didSet { save("notifyBatteryHealth", notifyBatteryHealth) } }
    @Published var notificationSound: Bool { didSet { save("notificationSound", notificationSound) } }
    @Published var notificationSoundName: String { didSet { save("notificationSoundName", notificationSoundName) } }

    @Published var loggingEnabled: Bool { didSet { save("loggingEnabled", loggingEnabled) } }
    @Published var logFolder: String { didSet { save("logFolder", logFolder) } }
    @Published var logTemperatures: Bool { didSet { save("logTemperatures", logTemperatures) } }
    @Published var logFanSpeeds: Bool { didSet { save("logFanSpeeds", logFanSpeeds) } }
    @Published var logNotifications: Bool { didSet { save("logNotifications", logNotifications) } }
    @Published var logDiagnostics: Bool { didSet { save("logDiagnostics", logDiagnostics) } }
    @Published var useISO8601Dates: Bool { didSet { save("useISO8601Dates", useISO8601Dates) } }
    @Published var logFileMode: LogFileMode { didSet { save("logFileMode", logFileMode.rawValue) } }

    @Published var fanControlMode: FanMode { didSet { save("fanControlMode", fanControlMode.rawValue) } }
    @Published var fanRules: [AutoRule] { didSet { saveRules() } }
    @Published var autoBoostGradualTime: Double { didSet { save("autoBoostGradualTime", autoBoostGradualTime) } }
    @Published var disableFanControlOnSleep: Bool { didSet { save("disableFanControlOnSleep", disableFanControlOnSleep) } }
    @Published var useManualInsteadOfMax: Bool { didSet { save("useManualInsteadOfMax", useManualInsteadOfMax) } }
    @Published var useAutoBoostInsteadOfMax: Bool { didSet { save("useAutoBoostInsteadOfMax", useAutoBoostInsteadOfMax) } }
    @Published var cpuThrottleFix: Bool { didSet { save("cpuThrottleFix", cpuThrottleFix) } }
    @Published var cpuThrottleMinLimit: Double { didSet { save("cpuThrottleMinLimit", cpuThrottleMinLimit) } }
    @Published var manualFanPercent: Double { didSet { save("manualFanPercent", manualFanPercent) } }

    init() {
        updateInterval = Self.load("updateInterval", default: 2)
        runMode = RunMode(rawValue: Self.load("runMode", default: "normal")) ?? .normal
        launchOnLogin = Self.load("launchOnLogin", default: false)
        extraLogging = Self.load("extraLogging", default: false)
        genericSensorMode = Self.load("genericSensorMode", default: false)

        showWindowHotKeyEnabled = Self.load("showWindowHotKeyEnabled", default: true)
        showWindowHotKey = Self.loadHotKey("showWindowHotKey", default: .showWindowDefault)
        toggleMenuHotKeyEnabled = Self.load("toggleMenuHotKeyEnabled", default: true)
        toggleMenuHotKey = Self.loadHotKey("toggleMenuHotKey", default: .toggleMenuDefault)

        menuShowTemperature = Self.load("menuShowTemperature", default: true)
        menuPrimaryMetric = Self.load("menuPrimaryMetric", default: "highestCPU")
        menuShowSecondTemperature = Self.load("menuShowSecondTemperature", default: true)
        menuSecondaryMetric = Self.load("menuSecondaryMetric", default: "averageCPU")
        menuShowFan = Self.load("menuShowFan", default: true)
        menuFanMetric = Self.load("menuFanMetric", default: "averageRPM")
        menuTextOrder = MenuTextOrder(rawValue: Self.load("menuTextOrder", default: "vertical")) ?? .vertical
        menuUseSmallerFont = Self.load("menuUseSmallerFont", default: true)
        menuUseShorterTitles = Self.load("menuUseShorterTitles", default: false)
        menuUseColors = Self.load("menuUseColors", default: true)
        menuUseOverrideSymbolColor = Self.load("menuUseOverrideSymbolColor", default: true)
        menuShowAppIcon = Self.load("menuShowAppIcon", default: true)
        menuShowHiddenAlert = Self.load("menuShowHiddenAlert", default: true)
        fanControlsPlacement = FanPlacement(rawValue: Self.load("fanControlsPlacement", default: "above")) ?? .above
        mainWindowPlacement = FanPlacement(rawValue: Self.load("mainWindowPlacement", default: "below")) ?? .below
        showActiveGPU = Self.load("showActiveGPU", default: true)

        tempUnit = TempUnit(rawValue: Self.load("tempUnit", default: "celsius")) ?? .celsius
        checkDriveTemps = Self.load("checkDriveTemps", default: false)
        maxTemperatures = Self.load("maxTemperatures", default: [String: Double]())

        useLocalNotifications = Self.load("useLocalNotifications", default: true)
        useEmailNotifications = Self.load("useEmailNotifications", default: false)
        emailUsername = Self.load("emailUsername", default: "")
        emailPassword = Self.load("emailPassword", default: "")
        emailUseAuthentication = Self.load("emailUseAuthentication", default: true)
        emailAllowEmptyPassword = Self.load("emailAllowEmptyPassword", default: false)
        emailServer = Self.load("emailServer", default: "")
        emailPort = Self.load("emailPort", default: "")
        emailEncryption = SMTPEncryption(rawValue: Self.load("emailEncryption", default: "none")) ?? .none
        emailRecipient = Self.load("emailRecipient", default: "")
        notifyAnySensor = Self.load("notifyAnySensor", default: true)
        notifyAnySensorLimit = Self.load("notifyAnySensorLimit", default: 100)
        notifyHighestCPU = Self.load("notifyHighestCPU", default: false)
        notifyHighestCPULimit = Self.load("notifyHighestCPULimit", default: 100)
        notifyFanBoost = Self.load("notifyFanBoost", default: false)
        notifyLastShutdown = Self.load("notifyLastShutdown", default: true)
        notifyBatteryHealth = Self.load("notifyBatteryHealth", default: true)
        notificationSound = Self.load("notificationSound", default: false)
        notificationSoundName = Self.load("notificationSoundName", default: "Basso")

        loggingEnabled = Self.load("loggingEnabled", default: false)
        logFolder = Self.load("logFolder", default: FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?.path ?? NSHomeDirectory())
        logTemperatures = Self.load("logTemperatures", default: true)
        logFanSpeeds = Self.load("logFanSpeeds", default: true)
        logNotifications = Self.load("logNotifications", default: true)
        logDiagnostics = Self.load("logDiagnostics", default: true)
        useISO8601Dates = Self.load("useISO8601Dates", default: true)
        logFileMode = LogFileMode(rawValue: Self.load("logFileMode", default: "appStartup")) ?? .appStartup

        fanControlMode = FanMode(rawValue: Self.load("fanControlMode", default: "autoMax")) ?? .autoMax
        if let data = Self.defaultsData("fanRules"), let rules = try? JSONDecoder().decode([AutoRule].self, from: data) {
            fanRules = rules
        } else {
            fanRules = [AutoRule(fanIndex: 0, percent: 100, sensorKey: "highestCPU", threshold: 80)]
        }
        autoBoostGradualTime = Self.load("autoBoostGradualTime", default: 5)
        disableFanControlOnSleep = Self.load("disableFanControlOnSleep", default: true)
        useManualInsteadOfMax = Self.load("useManualInsteadOfMax", default: false)
        useAutoBoostInsteadOfMax = Self.load("useAutoBoostInsteadOfMax", default: false)
        cpuThrottleFix = Self.load("cpuThrottleFix", default: true)
        cpuThrottleMinLimit = Self.load("cpuThrottleMinLimit", default: 90)
        manualFanPercent = Self.load("manualFanPercent", default: 100)
    }

    func resetToDefaults() {
        let domain = Bundle.main.bundleIdentifier ?? "com.macfanpro.app"
        defaults.removePersistentDomain(forName: domain)
        let fresh = AppSettings()
        updateInterval = fresh.updateInterval
        runMode = fresh.runMode
        launchOnLogin = fresh.launchOnLogin
        extraLogging = fresh.extraLogging
        genericSensorMode = fresh.genericSensorMode
        showWindowHotKeyEnabled = fresh.showWindowHotKeyEnabled
        showWindowHotKey = fresh.showWindowHotKey
        toggleMenuHotKeyEnabled = fresh.toggleMenuHotKeyEnabled
        toggleMenuHotKey = fresh.toggleMenuHotKey
        menuShowTemperature = fresh.menuShowTemperature
        menuPrimaryMetric = fresh.menuPrimaryMetric
        menuShowSecondTemperature = fresh.menuShowSecondTemperature
        menuSecondaryMetric = fresh.menuSecondaryMetric
        menuShowFan = fresh.menuShowFan
        menuFanMetric = fresh.menuFanMetric
        menuTextOrder = fresh.menuTextOrder
        menuUseSmallerFont = fresh.menuUseSmallerFont
        menuUseShorterTitles = fresh.menuUseShorterTitles
        menuUseColors = fresh.menuUseColors
        menuUseOverrideSymbolColor = fresh.menuUseOverrideSymbolColor
        menuShowAppIcon = fresh.menuShowAppIcon
        menuShowHiddenAlert = fresh.menuShowHiddenAlert
        fanControlsPlacement = fresh.fanControlsPlacement
        mainWindowPlacement = fresh.mainWindowPlacement
        showActiveGPU = fresh.showActiveGPU
        tempUnit = fresh.tempUnit
        checkDriveTemps = fresh.checkDriveTemps
        maxTemperatures = fresh.maxTemperatures
        useLocalNotifications = fresh.useLocalNotifications
        useEmailNotifications = fresh.useEmailNotifications
        emailUsername = fresh.emailUsername
        emailPassword = fresh.emailPassword
        emailUseAuthentication = fresh.emailUseAuthentication
        emailAllowEmptyPassword = fresh.emailAllowEmptyPassword
        emailServer = fresh.emailServer
        emailPort = fresh.emailPort
        emailEncryption = fresh.emailEncryption
        emailRecipient = fresh.emailRecipient
        notifyAnySensor = fresh.notifyAnySensor
        notifyAnySensorLimit = fresh.notifyAnySensorLimit
        notifyHighestCPU = fresh.notifyHighestCPU
        notifyHighestCPULimit = fresh.notifyHighestCPULimit
        notifyFanBoost = fresh.notifyFanBoost
        notifyLastShutdown = fresh.notifyLastShutdown
        notifyBatteryHealth = fresh.notifyBatteryHealth
        notificationSound = fresh.notificationSound
        notificationSoundName = fresh.notificationSoundName
        loggingEnabled = fresh.loggingEnabled
        logFolder = fresh.logFolder
        logTemperatures = fresh.logTemperatures
        logFanSpeeds = fresh.logFanSpeeds
        logNotifications = fresh.logNotifications
        logDiagnostics = fresh.logDiagnostics
        useISO8601Dates = fresh.useISO8601Dates
        logFileMode = fresh.logFileMode
        fanControlMode = fresh.fanControlMode
        fanRules = fresh.fanRules
        autoBoostGradualTime = fresh.autoBoostGradualTime
        disableFanControlOnSleep = fresh.disableFanControlOnSleep
        useManualInsteadOfMax = fresh.useManualInsteadOfMax
        useAutoBoostInsteadOfMax = fresh.useAutoBoostInsteadOfMax
        cpuThrottleFix = fresh.cpuThrottleFix
        cpuThrottleMinLimit = fresh.cpuThrottleMinLimit
        manualFanPercent = fresh.manualFanPercent
        launchOnLogin = false
    }

    func converted(_ celsius: Double) -> Double {
        tempUnit == .celsius ? celsius : celsius * 9 / 5 + 32
    }

    func temperatureString(_ celsius: Double, includeUnit: Bool = true) -> String {
        let value = Int(converted(celsius).rounded())
        return includeUnit ? "\(value)\(tempUnit.symbol)" : "\(value)"
    }

    func shortTemperatureString(_ celsius: Double) -> String {
        "\(Int(converted(celsius).rounded()))°"
    }

    func limitString(_ celsius: Double) -> String {
        "\(Int(converted(celsius).rounded()))\(tempUnit.symbol)"
    }

    private func save(_ key: String, _ value: Any) {
        defaults.set(value, forKey: prefix + key)
    }

    private func saveHotKey(_ key: String, _ shortcut: HotKeyShortcut) {
        if let data = try? JSONEncoder().encode(shortcut) { defaults.set(data, forKey: prefix + key) }
    }

    private func saveRules() {
        if let data = try? JSONEncoder().encode(fanRules) { defaults.set(data, forKey: prefix + "fanRules") }
    }

    private static func load<T>(_ key: String, default fallback: T) -> T {
        UserDefaults.standard.object(forKey: "MacFanPro." + key) as? T ?? fallback
    }

    private static func loadHotKey(_ key: String, default fallback: HotKeyShortcut) -> HotKeyShortcut {
        guard let data = UserDefaults.standard.data(forKey: "MacFanPro." + key),
              let shortcut = try? JSONDecoder().decode(HotKeyShortcut.self, from: data) else { return fallback }
        return shortcut
    }

    private static func defaultsData(_ key: String) -> Data? {
        UserDefaults.standard.data(forKey: "MacFanPro." + key)
    }
}

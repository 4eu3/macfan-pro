import AppKit
import Combine
import Foundation
import ServiceManagement

final class AppModel: ObservableObject {
    let settings: AppSettings
    let hardware: HardwareInfo
    let logger: CSVLogger
    let notifications: NotificationManager
    let helper = HelperClient()
    let installer = HelperInstaller()

    @Published private(set) var readings: [SensorReading] = []
    @Published private(set) var metrics: Metrics = .empty
    @Published private(set) var fans: [FanInfo] = []
    @Published private(set) var diagnostics: [DiagnosticItem] = []
    @Published private(set) var lastUpdated = Date()
    @Published private(set) var isRefreshing = false
    @Published var selectedCategory: SensorCategory = .all
    @Published var fanMode: FanMode
    @Published var helperConnected = false
    @Published var helperInstalled = false
    @Published var isInstallingHelper = false
    @Published var autoBoostActive = false
    @Published var errorMessage: String?
    @Published var lastCommandError: String?
    @Published var hasAttemptedHelperCheck = false

    private var timer: Timer?
    private var heartbeatTimer: Timer?
    private var pingTimer: Timer?
    private var cancellables = Set<AnyCancellable>()
    private let readQueue = DispatchQueue(label: "com.macfanpro.sensor-reader", qos: .userInitiated)
    private var cachedDefinitions: [SensorDefinition]?
    private var lastValidValues: [String: Double] = [:]
    private var refreshInFlight = false
    private var fanCommandInFlight = false
    private var lastAppliedAuto = false
    private var lastAppliedTarget: Double = -1
    private var rampGoal: Double?
    private var lastRulesTriggered = false
    private var started = false
    private var lastHelperPing = Date.distantPast
    private var helperPollAttempts = 0
    private var sleepObserver: NSObjectProtocol?
    private var wakeObserver: NSObjectProtocol?

    init(settings: AppSettings) {
        self.settings = settings
        self.hardware = HardwareInfo.current()
        self.logger = CSVLogger(settings: settings)
        self.notifications = NotificationManager(settings: settings)
        self.fanMode = settings.fanControlMode
        self.diagnostics = Diagnostics.items(readings: [], fans: [], hardware: hardware)
        configureObservers()
    }

    deinit {
        timer?.invalidate()
        heartbeatTimer?.invalidate()
        pingTimer?.invalidate()
        if let sleepObserver { NSWorkspace.shared.notificationCenter.removeObserver(sleepObserver) }
        if let wakeObserver { NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver) }
    }

    func start() {
        guard !started else { return }
        started = true
        SMC.shared.open()
        notifications.requestAuthorizationIfNeeded()
        logger.startSession()
        installSleepObservers()
        refresh(forceDefinitions: true)
        scheduleTimer()
        scheduleHeartbeat()
        checkHelper(attempt: 0)
        applyLaunchAtLoginState()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            self?.notifications.requestAuthorizationIfNeeded()
        }
    }

    func shutdown() {
        timer?.invalidate()
        heartbeatTimer?.invalidate()
        pingTimer?.invalidate()
        if helperConnected || helperInstalled {
            for fan in fans {
                helper.setAutoSynchronously(index: fan.index)
            }
        }
        logger.stop()
    }

    // MARK: - Settings observation

    private func configureObservers() {
        settings.$updateInterval
            .removeDuplicates()
            .sink { [weak self] _ in self?.scheduleTimer() }
            .store(in: &cancellables)

        settings.$genericSensorMode
            .removeDuplicates()
            .sink { [weak self] _ in
                guard let self else { return }
                self.readQueue.async {
                    self.cachedDefinitions = nil
                }
                self.refresh(forceDefinitions: true)
            }
            .store(in: &cancellables)

        settings.$fanControlMode
            .removeDuplicates()
            .sink { [weak self] mode in
                guard let self else { return }
                self.fanMode = mode
                self.lastAppliedTarget = -1
                self.lastAppliedAuto = false
                self.rampGoal = nil
                self.applyFanControl(force: true)
            }
            .store(in: &cancellables)

        settings.$loggingEnabled
            .removeDuplicates()
            .sink { [weak self] enabled in
                guard let self else { return }
                if enabled { self.logger.startSession() }
            }
            .store(in: &cancellables)

        settings.$useLocalNotifications
            .removeDuplicates()
            .sink { [weak self] enabled in
                if enabled { self?.notifications.requestAuthorizationIfNeeded() }
            }
            .store(in: &cancellables)

        settings.$fanRules
            .removeDuplicates()
            .sink { [weak self] _ in
                self?.lastAppliedTarget = -1
                self?.applyFanControl(force: true)
            }
            .store(in: &cancellables)

        settings.$useAutoBoostInsteadOfMax
            .removeDuplicates()
            .sink { [weak self] _ in
                self?.lastAppliedTarget = -1
                self?.applyFanControl(force: true)
            }
            .store(in: &cancellables)

        settings.$useManualInsteadOfMax
            .removeDuplicates()
            .sink { [weak self] _ in
                self?.lastAppliedTarget = -1
                self?.applyFanControl(force: true)
            }
            .store(in: &cancellables)

        settings.$manualFanPercent
            .removeDuplicates()
            .sink { [weak self] _ in
                self?.lastAppliedTarget = -1
                self?.applyFanControl(force: true)
            }
            .store(in: &cancellables)
    }

    private func installSleepObservers() {
        let center = NSWorkspace.shared.notificationCenter
        sleepObserver = center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self else { return }
            if self.settings.disableFanControlOnSleep {
                self.helper.restoreAuto(fans: self.fans)
                self.lastAppliedAuto = true
                self.lastAppliedTarget = -1
            }
        }
        wakeObserver = center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                self.lastAppliedAuto = false
                self.lastAppliedTarget = -1
                self.refresh(forceDefinitions: false)
                self.applyFanControl(force: true)
            }
        }
    }

    // MARK: - Timers

    private func scheduleTimer() {
        timer?.invalidate()
        let interval = max(1, min(60, settings.updateInterval))
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            self?.refresh(forceDefinitions: false)
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func scheduleHeartbeat() {
        heartbeatTimer?.invalidate()
        let timer = Timer(timeInterval: 5, repeats: true) { [weak self] _ in
            guard let self, self.helperConnected else { return }
            self.helper.heartbeat()
        }
        RunLoop.main.add(timer, forMode: .common)
        heartbeatTimer = timer

        pingTimer?.invalidate()
        let ping = Timer(timeInterval: 30, repeats: true) { [weak self] _ in
            self?.checkHelper(attempt: 0)
        }
        RunLoop.main.add(ping, forMode: .common)
        pingTimer = ping
    }

    // MARK: - Refreshing

    func refresh(forceDefinitions: Bool = false) {
        guard !refreshInFlight else { return }
        refreshInFlight = true
        isRefreshing = true
        readQueue.async { [weak self] in
            guard let self else { return }
            if forceDefinitions { self.cachedDefinitions = nil }
            if self.cachedDefinitions == nil {
                self.cachedDefinitions = SensorCatalog.definitions(for: self.hardware, genericMode: self.settings.genericSensorMode)
            }
            let definitions = self.cachedDefinitions ?? []
            let storedMax = self.settings.maxTemperatures
            var newReadings: [SensorReading] = []
            newReadings.reserveCapacity(definitions.count)
            for definition in definitions {
                guard let rawValue = SMC.shared.value(definition.key), rawValue.isFinite else { continue }
                // The SMC can briefly return 1.0 °C for a powered-down GPU
                // or CPU sensor. Keep the last plausible reading instead of
                // displaying an impossible temperature.
                let value: Double
                if rawValue >= 5 && rawValue <= 120 {
                    value = rawValue
                    self.lastValidValues[definition.key] = rawValue
                } else if let previous = self.lastValidValues[definition.key] {
                    value = previous
                } else {
                    continue
                }
                let maximum = max(storedMax[definition.key] ?? value, value)
                newReadings.append(SensorReading(
                    id: definition.key,
                    name: definition.name,
                    category: definition.category,
                    role: definition.role,
                    celsius: value,
                    maxCelsius: maximum,
                    isGeneric: definition.isGeneric
                ))
            }
            let fanReadings = SMC.shared.fans()
            DispatchQueue.main.async {
                self.refreshInFlight = false
                self.isRefreshing = false
                self.lastUpdated = Date()
                self.readings = newReadings
                if !fanReadings.isEmpty { self.fans = fanReadings }
                self.metrics = Self.metrics(from: newReadings, fans: fanReadings)
                self.diagnostics = Diagnostics.items(readings: newReadings, fans: fanReadings, hardware: self.hardware)
                self.updateStoredMaximums(newReadings)
                self.applyFanControl(force: false)
                self.logger.log(readings: newReadings, fans: fanReadings, metrics: self.metrics)
                self.notifications.evaluate(readings: newReadings, metrics: self.metrics, fanBoostActive: self.autoBoostActive, logger: self.logger)
            }
        }
    }

    private static func metrics(from readings: [SensorReading], fans: [FanInfo]) -> Metrics {
        let cpu = readings.filter { $0.role == .cpu && $0.celsius >= 10 && $0.celsius <= 120 }.map(\.celsius)
        let gpu = readings.filter { $0.role == .gpu && $0.celsius >= 10 && $0.celsius <= 120 }.map(\.celsius)
        let all = readings.filter { $0.celsius >= 5 && $0.celsius <= 120 }.map(\.celsius)
        return Metrics(
            averageComputer: all.isEmpty ? nil : all.reduce(0, +) / Double(all.count),
            highestCPU: cpu.max(),
            averageCPU: cpu.isEmpty ? nil : cpu.reduce(0, +) / Double(cpu.count),
            highestGPU: gpu.max(),
            averageGPU: gpu.isEmpty ? nil : gpu.reduce(0, +) / Double(gpu.count),
            fanRPM: fans.first?.actualRPM
        )
    }

    private func updateStoredMaximums(_ readings: [SensorReading]) {
        var maximums = settings.maxTemperatures
        var changed = false
        for reading in readings {
            if let existing = maximums[reading.id] {
                if reading.celsius > existing + 0.01 {
                    maximums[reading.id] = reading.celsius
                    changed = true
                }
            } else {
                maximums[reading.id] = reading.celsius
                changed = true
            }
        }
        if changed { settings.maxTemperatures = maximums }
    }

    func resetMaxTemperatures() {
        settings.maxTemperatures = [:]
        refresh()
    }

    // MARK: - Fan control

    func setFanMode(_ mode: FanMode) {
        fanMode = mode
        settings.fanControlMode = mode
        lastAppliedAuto = false
        lastAppliedTarget = -1
        rampGoal = nil
        if mode != .system && !helperConnected {
            checkHelper(attempt: 0)
        }
        applyFanControl(force: true)
    }

    private func applyFanControl(force: Bool) {
        guard helperConnected, !fanCommandInFlight, let fan = fans.first else { return }
        let mode = fanMode
        switch mode {
        case .system:
            guard force || !lastAppliedAuto else { return }
            fanCommandInFlight = true
            helper.setAuto(index: fan.index) { [weak self] result in
                guard let self else { return }
                self.fanCommandInFlight = false
                switch result {
                case .success(let updated):
                    self.fans = self.fans.map { $0.index == updated.index ? updated : $0 }
                    self.lastAppliedAuto = true
                    self.lastAppliedTarget = -1
                    self.rampGoal = nil
                    self.autoBoostActive = false
                    self.lastRulesTriggered = false
                    self.lastCommandError = nil
                case .failure(let error):
                    self.lastCommandError = error.localizedDescription
                }
            }

        case .max, .autoMax:
            let (desired, triggered) = desiredTarget(for: fan)
            autoBoostActive = triggered && mode == .autoMax && settings.useAutoBoostInsteadOfMax
            if let desired {
                lastRulesTriggered = true
                applyTarget(desired, fan: fan, force: force)
            } else {
                lastRulesTriggered = false
                if force || !lastAppliedAuto {
                    fanCommandInFlight = true
                    helper.setAuto(index: fan.index) { [weak self] result in
                        guard let self else { return }
                        self.fanCommandInFlight = false
                        switch result {
                        case .success(let updated):
                            self.fans = self.fans.map { $0.index == updated.index ? updated : $0 }
                            self.lastAppliedAuto = true
                            self.lastAppliedTarget = -1
                            self.rampGoal = nil
                            self.lastCommandError = nil
                        case .failure(let error):
                            self.lastCommandError = error.localizedDescription
                        }
                    }
                }
            }
        }
    }

    private func desiredTarget(for fan: FanInfo) -> (Double?, Bool) {
        if fanMode == .max {
            let percent = settings.useManualInsteadOfMax ? settings.manualFanPercent : 100
            return (fan.maxRPM * percent / 100, true)
        }
        guard fanMode == .autoMax else { return (nil, false) }
        if settings.useAutoBoostInsteadOfMax {
            guard let cpu = metrics.highestCPU else { return (nil, false) }
            let threshold = settings.fanRules.first?.threshold ?? 80
            guard cpu >= threshold else { return (nil, false) }
            let ratio = min(1.0, max(0.0, (cpu - threshold) / 20.0))
            let percent = max(0.35, ratio)
            return (fan.maxRPM * percent, true)
        }
        var matchedPercent: Int?
        for rule in settings.fanRules {
            guard rule.fanIndex == fan.index || rule.fanIndex < 0 else { continue }
            let value: Double?
            if rule.sensorKey == "highestCPU" || rule.sensorKey == "averageCPU" || rule.sensorKey == "highestGPU" || rule.sensorKey == "averageGPU" || rule.sensorKey == "averageComputer" || rule.sensorKey.hasPrefix("key:") {
                value = SensorCatalog.value(for: rule.sensorKey, readings: readings)
            } else {
                value = readings.first(where: { $0.id == rule.sensorKey })?.celsius
            }
            if let value, value >= rule.threshold {
                matchedPercent = max(matchedPercent ?? 0, rule.percent)
            }
        }
        if let percent = matchedPercent {
            return (fan.maxRPM * Double(percent) / 100, true)
        }
        return (nil, false)
    }

    private func applyTarget(_ desired: Double, fan: FanInfo, force: Bool) {
        let clamped = min(max(desired, fan.minRPM), fan.maxRPM)
        let gradual = max(0, settings.autoBoostGradualTime)
        var target = clamped

        if !force, gradual > 0, lastAppliedTarget > 0, abs(clamped - lastAppliedTarget) > 40 {
            let step = max(1, abs(clamped - lastAppliedTarget) * min(1, max(1, settings.updateInterval) / gradual))
            target = lastAppliedTarget + (clamped > lastAppliedTarget ? step : -step)
            if abs(target - clamped) < 40 { target = clamped }
        }

        if !force, !lastAppliedAuto, lastAppliedTarget > 0, abs(target - lastAppliedTarget) < 30 {
            return
        }
        fanCommandInFlight = true
        helper.setFan(index: fan.index, rpm: target) { [weak self] result in
            guard let self else { return }
            self.fanCommandInFlight = false
            switch result {
            case .success(let updated):
                self.fans = self.fans.map { $0.index == updated.index ? updated : $0 }
                self.lastAppliedAuto = false
                self.lastAppliedTarget = updated.targetRPM
                self.lastCommandError = nil
            case .failure(let error):
                self.lastCommandError = error.localizedDescription
            }
        }
    }

    // MARK: - Helper management

    func checkHelper(attempt: Int) {
        hasAttemptedHelperCheck = true
        helperInstalled = installer.isInstalled
        helper.ping { [weak self] connected in
            guard let self else { return }
            self.helperConnected = connected
            if connected {
                self.helperPollAttempts = 0
                self.lastHelperPing = Date()
                self.applyFanControl(force: true)
            } else if self.helperInstalled, attempt < 10 {
                self.helperPollAttempts += 1
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    self.checkHelper(attempt: attempt + 1)
                }
            }
        }
    }

    func installHelper(completion: ((Bool) -> Void)? = nil) {
        guard !isInstallingHelper else { return }
        isInstallingHelper = true
        errorMessage = nil
        installer.install { [weak self] result in
            guard let self else { return }
            self.isInstallingHelper = false
            switch result {
            case .success:
                self.helperInstalled = true
                self.checkHelper(attempt: 0)
                self.errorMessage = nil
                completion?(true)
            case .failure(let error):
                self.errorMessage = error.localizedDescription
                completion?(false)
            }
        }
    }

    func uninstallHelper(completion: ((Bool) -> Void)? = nil) {
        isInstallingHelper = true
        installer.uninstall { [weak self] result in
            guard let self else { return }
            self.isInstallingHelper = false
            switch result {
            case .success:
                self.helperConnected = false
                self.helperInstalled = false
                self.errorMessage = nil
                completion?(true)
            case .failure(let error):
                self.errorMessage = error.localizedDescription
                completion?(false)
            }
        }
    }

    // MARK: - Launch at login

    func applyLaunchAtLoginState() {
        let service = SMAppService.mainApp
        let enabled = service.status == .enabled
        if settings.launchOnLogin != enabled {
            settings.launchOnLogin = enabled
        }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        let service = SMAppService.mainApp
        do {
            if enabled {
                try service.register()
            } else {
                try service.unregister()
            }
            settings.launchOnLogin = enabled
        } catch {
            errorMessage = "Could not \(enabled ? "enable" : "disable") launch at login: \(error.localizedDescription)"
            settings.launchOnLogin = service.status == .enabled
        }
    }

    // MARK: - Convenience

    var filteredReadings: [SensorReading] {
        if selectedCategory == .all { return readings }
        return readings.filter { $0.category == selectedCategory }
    }

    var primaryTemperature: Double? {
        guard settings.menuShowTemperature else { return nil }
        return SensorCatalog.value(for: settings.menuPrimaryMetric, readings: readings)
    }

    var secondaryTemperature: Double? {
        guard settings.menuShowSecondTemperature else { return nil }
        if settings.menuShowFan && settings.menuShowTemperature {
            return SensorCatalog.value(for: settings.menuSecondaryMetric, readings: readings)
        }
        return SensorCatalog.value(for: settings.menuSecondaryMetric, readings: readings)
    }

    var modelSummary: String {
        "\(hardware.marketingName) · \(hardware.chipDisplayName) · \(hardware.performanceCores + hardware.efficiencyCores) cores"
    }

    func selectMenuMetric(_ metric: String, secondary: Bool) {
        if secondary {
            settings.menuSecondaryMetric = metric
        } else {
            settings.menuPrimaryMetric = metric
        }
    }

    func clearError() {
        errorMessage = nil
    }
}

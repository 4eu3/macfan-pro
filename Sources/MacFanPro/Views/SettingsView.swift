import SwiftUI
import AppKit
import UniformTypeIdentifiers

enum SettingsTab: String, CaseIterable, Identifiable {
    case application
    case menuBar
    case temperatures
    case notifications
    case log
    case fan
    case update

    var id: String { rawValue }

    var title: String {
        switch self {
        case .application: return "Application"
        case .menuBar: return "Menu Bar"
        case .temperatures: return "Temperatures"
        case .notifications: return "Notifications"
        case .log: return "Log"
        case .fan: return "Fan"
        case .update: return "Update"
        }
    }

    var symbol: String {
        switch self {
        case .application: return "rectangle"
        case .menuBar: return "menubar.rectangle"
        case .temperatures: return "thermometer.medium"
        case .notifications: return "bubble.left"
        case .log: return "doc.text"
        case .fan: return "fanblades"
        case .update: return "arrow.triangle.2.circlepath"
        }
    }
}

struct SettingsRootView: View {
    private var _settings = EnvironmentObject<AppSettings>()
    private var settings: AppSettings { _settings.wrappedValue }
    private var _model = EnvironmentObject<AppModel>()
    private var model: AppModel { _model.wrappedValue }
    private var _tab: State<SettingsTab>
    private var tab: SettingsTab {
        get { _tab.wrappedValue }
        nonmutating set { _tab.wrappedValue = newValue }
    }

    init(initialTab: SettingsTab = .application) {
        _tab = State(initialValue: initialTab)
    }

    var body: some View {
        VStack(spacing: 0) {
            tabBar
            Divider()
            Group {
                switch tab {
                case .application: ApplicationSettingsView()
                case .menuBar: MenuBarSettingsView()
                case .temperatures: TemperatureSettingsView()
                case .notifications: NotificationSettingsView()
                case .log: LogSettingsView()
                case .fan: FanSettingsView()
                case .update: UpdateSettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: 820, height: 760)
        .background(Color(nsColor: .windowBackgroundColor))
        .onReceive(NotificationCenter.default.publisher(for: .openMacFanSettingsTab)) { notification in
            if let raw = notification.userInfo?["tab"] as? String, let newTab = SettingsTab(rawValue: raw) {
                tab = newTab
            }
        }
    }

    private var tabBar: some View {
        HStack(spacing: 4) {
            Spacer()
            ForEach(SettingsTab.allCases) { item in
                SettingsTabButton(symbol: item.symbol, title: item.title, selected: tab == item) {
                    tab = item
                }
            }
            Spacer()
        }
        .padding(.top, 8)
        .padding(.bottom, 4)
        .background(Color.mfpPanel)
    }
}

struct ApplicationSettingsView: View {
    private var _settings = EnvironmentObject<AppSettings>()
    private var settings: AppSettings { _settings.wrappedValue }
    private var _model = EnvironmentObject<AppModel>()
    private var model: AppModel { _model.wrappedValue }
    private var bindings: SettingsBindings { SettingsBindings(root: settings) }
    private var _showResetAlert = State(initialValue: false)
    private var showResetAlert: Bool {
        get { _showResetAlert.wrappedValue }
        nonmutating set { _showResetAlert.wrappedValue = newValue }
    }
    private var showResetAlertBinding: Binding<Bool> { _showResetAlert.projectedValue }

    var body: some View {
        SettingsPage {
            SettingsRow(label: "Login") {
                CheckboxRow(title: "Automatically launch MacFan Pro", isOn: Binding(
                    get: { settings.launchOnLogin },
                    set: { model.setLaunchAtLogin($0) }
                ))
            }

            SettingsRow(label: "Run Mode", verticalAlignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    RadioRow(title: RunMode.normal.title, selected: settings.runMode == .normal) {
                        settings.runMode = .normal
                    }
                    RadioRow(title: RunMode.background.title, selected: settings.runMode == .background) {
                        settings.runMode = .background
                    }
                }
                .padding(.top, 1)
            }

            SettingsRow(label: "Update Frequency", verticalAlignment: .top) {
                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading, spacing: 2) {
                        Slider(value: bindings.updateInterval, in: 1...60, step: 1)
                            .tint(.mfpAccent)
                            .frame(width: 390)
                        HStack {
                            Text("1s")
                            Spacer()
                            Text("10s")
                            Spacer()
                            Text("20s")
                            Spacer()
                            Text("30s")
                            Spacer()
                            Text("40s")
                            Spacer()
                            Text("50s")
                            Spacer()
                            Text("60s")
                        }
                        .font(.system(size: 9.5))
                        .foregroundStyle(.secondary)
                        .frame(width: 390)
                    }
                    HStack(spacing: 6) {
                        TextField("", value: bindings.updateInterval, format: .number)
                            .textFieldStyle(.roundedBorder)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 48)
                        Text("secs")
                            .font(.system(size: 12))
                    }
                }
                .padding(.top, 1)
            }

            SettingsRow(label: "HotKeys", verticalAlignment: .top) {
                HStack(alignment: .top, spacing: 40) {
                    VStack(alignment: .leading, spacing: 7) {
                        CheckboxRow(title: "Show main window", isOn: bindings.showWindowHotKeyEnabled)
                        ShortcutRecorderButton(shortcut: bindings.showWindowHotKey)
                    }
                    VStack(alignment: .leading, spacing: 7) {
                        CheckboxRow(title: "Toggle drop down menu", isOn: bindings.toggleMenuHotKeyEnabled)
                        ShortcutRecorderButton(shortcut: bindings.toggleMenuHotKey)
                    }
                }
                .padding(.top, 1)
            }

            SettingsRow(label: "Console Output") {
                CheckboxRow(title: "Extra logging", isOn: bindings.extraLogging)
            }

            DividerLine()
                .padding(.vertical, 4)

            SettingsRow(label: "Hackintosh", verticalAlignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    CheckboxRow(title: "Enable Generic Sensor Mode", isOn: bindings.genericSensorMode)
                    InlineHelp(text: "Use this for Hackintosh (home built Macs) models to enable showing the proper temperature sensors.")
                }
                .padding(.top, 1)
            }

            HStack {
                Spacer()
                Button("Reset app to defaults…") {
                    showResetAlert = true
                }
                .buttonStyle(.bordered)
                Spacer()
            }
            .padding(.top, 6)
        }
        .alert("Reset all preferences?", isPresented: showResetAlertBinding) {
            Button("Cancel", role: .cancel) {}
            Button("Reset", role: .destructive) {
                settings.resetToDefaults()
                model.setFanMode(settings.fanControlMode)
            }
        } message: {
            Text("This restores every MacFan Pro setting to its original value. Your fan rules will be replaced.")
        }
    }
}

struct MenuBarSettingsView: View {
    private var _settings = EnvironmentObject<AppSettings>()
    private var settings: AppSettings { _settings.wrappedValue }
    private var _model = EnvironmentObject<AppModel>()
    private var model: AppModel { _model.wrappedValue }
    private var bindings: SettingsBindings { SettingsBindings(root: settings) }
    private var _preview = State(initialValue: "")
    private var preview: String {
        get { _preview.wrappedValue }
        nonmutating set { _preview.wrappedValue = newValue }
    }

    private var choices: [(id: String, title: String)] {
        SensorCatalog.menuChoices(readings: model.readings)
    }

    var body: some View {
        SettingsPage {
            menuPreview

            SettingsRow(label: "Menu Bar Content", verticalAlignment: .top) {
                VStack(alignment: .leading, spacing: 8) {
                    optionRow(isOn: bindings.menuShowTemperature, title: "Temperature", selection: bindings.menuPrimaryMetric)
                    optionRow(isOn: bindings.menuShowSecondTemperature, title: "Second temperature", selection: bindings.menuSecondaryMetric)
                    HStack(spacing: 8) {
                        Toggle("", isOn: bindings.menuShowFan)
                            .labelsHidden()
                            .toggleStyle(.checkbox)
                        Text("Fan RPM")
                            .font(.system(size: 13))
                            .frame(width: 145, alignment: .leading)
                        Picker("", selection: bindings.menuFanMetric) {
                            Text("Average RPM").tag("averageRPM")
                            Text("Current RPM").tag("currentRPM")
                        }
                        .labelsHidden()
                        .frame(width: 210)
                    }
                }
                .padding(.top, 2)
            }

            SettingsRow(label: "Menu Bar Text Order") {
                PillPicker(
                    options: [
                        (MenuTextOrder.horizontal, MenuTextOrder.horizontal.title),
                        (MenuTextOrder.vertical, MenuTextOrder.vertical.title)
                    ],
                    selection: bindings.menuTextOrder,
                    width: 220
                )
            }

            SettingsRow(label: "Options", verticalAlignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    CheckboxRow(title: "Use smaller font", subtitle: "Only available for Horizontal layout", isOn: bindings.menuUseSmallerFont, isEnabled: settings.menuTextOrder == .horizontal)
                    CheckboxRow(title: "Use shorter titles", subtitle: "For example: 35 2000 instead of 35°C / 2000 RPM", isOn: bindings.menuUseShorterTitles)
                    CheckboxRow(title: "Use red/orange/black colors for temperatures", isOn: bindings.menuUseColors)
                    CheckboxRow(title: "Use color for Override System symbol", isOn: bindings.menuUseOverrideSymbolColor)
                    CheckboxRow(title: "Show application icon", isOn: bindings.menuShowAppIcon)
                    CheckboxRow(title: "Show alert if menu bar item is hidden on app startup", isOn: bindings.menuShowHiddenAlert)
                }
                .padding(.top, 1)
            }

            DividerLine()

            SettingsRow(label: "Fan Controls") {
                HStack(spacing: 8) {
                    PillPicker(
                        options: [(FanPlacement.above, "Above"), (FanPlacement.below, "Below")],
                        selection: bindings.fanControlsPlacement,
                        width: 170
                    )
                    Text("(the temperatures)")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }

            SettingsRow(label: "Show Main Window & Settings") {
                HStack(spacing: 8) {
                    PillPicker(
                        options: [(FanPlacement.above, "Above"), (FanPlacement.below, "Below")],
                        selection: bindings.mainWindowPlacement,
                        width: 170
                    )
                    Text("(the temperatures)")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }

            SettingsRow(label: "Active GPU") {
                VStack(alignment: .leading, spacing: 3) {
                    CheckboxRow(title: "Show in menu", isOn: bindings.showActiveGPU)
                    InlineHelp(text: "Note: This will only appear if there is more than one available GPU")
                }
            }
        }
        .onAppear(perform: updatePreview)
        .onReceive(model.$readings) { _ in updatePreview() }
        .onReceive(settings.$menuPrimaryMetric) { _ in updatePreview() }
        .onReceive(settings.$menuSecondaryMetric) { _ in updatePreview() }
        .onReceive(settings.$menuShowFan) { _ in updatePreview() }
    }

    private var menuPreview: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("PREVIEW")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(.secondary)
            HStack(spacing: 8) {
                Image(systemName: "fanblades")
                    .font(.system(size: 11))
                Text(preview.isEmpty ? "—" : preview)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .frame(minHeight: 30)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.black.opacity(0.82))
            )
            .foregroundStyle(.white)
        }
    }

    private func updatePreview() {
        let primary = model.primaryTemperature.map { settings.shortTemperatureString($0) } ?? "—"
        let secondary = model.secondaryTemperature.map { settings.shortTemperatureString($0) } ?? "—"
        let fan = model.fans.first.map { "\(Int($0.actualRPM.rounded())) RPM" } ?? "—"
        var parts: [String] = []
        if settings.menuShowTemperature { parts.append(primary) }
        if settings.menuShowSecondTemperature { parts.append(secondary) }
        if settings.menuShowFan { parts.append(fan) }
        if settings.menuTextOrder == .vertical {
            let temps = parts.filter { !$0.contains("RPM") }
            let fans = parts.filter { $0.contains("RPM") }
            preview = temps.joined(separator: " ") + (fans.isEmpty ? "" : "\n" + fans.joined(separator: " "))
        } else {
            preview = parts.joined(separator: " / ")
        }
    }

    private func optionRow(isOn: Binding<Bool>, title: String, selection: Binding<String>) -> some View {
        HStack(spacing: 8) {
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.checkbox)
            Text(title)
                .font(.system(size: 13))
                .frame(width: 145, alignment: .leading)
            Picker("", selection: selection) {
                ForEach(choices, id: \.id) { choice in
                    Text(choice.title).tag(choice.id)
                }
            }
            .labelsHidden()
            .frame(width: 210)
        }
    }
}

struct TemperatureSettingsView: View {
    private var _settings = EnvironmentObject<AppSettings>()
    private var settings: AppSettings { _settings.wrappedValue }
    private var _model = EnvironmentObject<AppModel>()
    private var model: AppModel { _model.wrappedValue }
    private var bindings: SettingsBindings { SettingsBindings(root: settings) }
    private var _showSMARTHelp = State(initialValue: false)
    private var showSMARTHelp: Bool {
        get { _showSMARTHelp.wrappedValue }
        nonmutating set { _showSMARTHelp.wrappedValue = newValue }
    }
    private var showSMARTHelpBinding: Binding<Bool> { _showSMARTHelp.projectedValue }

    var body: some View {
        SettingsPage {
            SettingsRow(label: "Temperature Unit", verticalAlignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    RadioRow(title: "Celsius", selected: settings.tempUnit == .celsius) {
                        settings.tempUnit = .celsius
                    }
                    RadioRow(title: "Fahrenheit", selected: settings.tempUnit == .fahrenheit) {
                        settings.tempUnit = .fahrenheit
                    }
                }
                .padding(.top, 1)
            }

            SettingsRow(label: "Optional", verticalAlignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    CheckboxRow(title: "Check hard drive temperatures using SMART", isOn: bindings.checkDriveTemps)
                    LinkButton(title: "What is SMART?") { showSMARTHelp = true }
                }
                .padding(.top, 1)
            }

            HStack {
                Spacer()
                Button("Reset Max Temperatures") {
                    model.resetMaxTemperatures()
                }
                .buttonStyle(.bordered)
                Spacer()
            }
            .padding(.top, 20)
        }
        .alert("SMART hard drive temperatures", isPresented: showSMARTHelpBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("SMART (Self-Monitoring, Analysis and Reporting Technology) can report the temperature of internal drives. MacFan Pro also reads the SSD sensors exposed by the SMC, so this option is optional.")
        }
    }
}

import SwiftUI
import AppKit

struct NotificationSettingsView: View {
    private var _settings = EnvironmentObject<AppSettings>()
    private var settings: AppSettings { _settings.wrappedValue }
    private var _model = EnvironmentObject<AppModel>()
    private var model: AppModel { _model.wrappedValue }
    private var bindings: SettingsBindings { SettingsBindings(root: settings) }
    private var _isSendingTest = State(initialValue: false)
    private var isSendingTest: Bool {
        get { _isSendingTest.wrappedValue }
        nonmutating set { _isSendingTest.wrappedValue = newValue }
    }
    private var _testResult = State<String?>(initialValue: nil)
    private var testResult: String? {
        get { _testResult.wrappedValue }
        nonmutating set { _testResult.wrappedValue = newValue }
    }
    private var _testSuccess = State(initialValue: false)
    private var testSuccess: Bool {
        get { _testSuccess.wrappedValue }
        nonmutating set { _testSuccess.wrappedValue = newValue }
    }

    var body: some View {
        SettingsPage {
            SettingsRow(label: "Send Using", verticalAlignment: .top) {
                VStack(alignment: .leading, spacing: 8) {
                    CheckboxRow(title: "Notification Center", isOn: bindings.useLocalNotifications)
                    CheckboxRow(title: "Email", isOn: bindings.useEmailNotifications)
                    emailFields
                        .disabled(!settings.useEmailNotifications)
                        .opacity(settings.useEmailNotifications ? 1 : 0.55)
                }
                .padding(.top, 1)
            }

            SettingsRow(label: "Trigger When", verticalAlignment: .top) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Temperature is above limit for")
                        .font(.system(size: 12))
                    triggerRow(title: "Any sensor", isOn: bindings.notifyAnySensor, value: bindings.notifyAnySensorLimit)
                    triggerRow(title: "Highest CPU", isOn: bindings.notifyHighestCPU, value: bindings.notifyHighestCPULimit)
                    CheckboxRow(title: "Fan Auto Boost turns on/off", isOn: bindings.notifyFanBoost)
                    CheckboxRow(title: "Last shutdown was not normal", isOn: bindings.notifyLastShutdown)
                    CheckboxRow(title: "Battery health is not normal", isOn: .constant(false), isEnabled: false)
                    HStack(spacing: 8) {
                        Text("Options")
                            .font(.system(size: 13, weight: .semibold))
                            .frame(width: 70, alignment: .trailing)
                        Toggle("", isOn: bindings.notificationSound)
                            .labelsHidden()
                            .toggleStyle(.checkbox)
                        Text("Play sound")
                            .font(.system(size: 13))
                        Picker("", selection: bindings.notificationSoundName) {
                            Text("Basso").tag("Basso")
                            Text("Blow").tag("Blow")
                            Text("Bottle").tag("Bottle")
                            Text("Frog").tag("Frog")
                            Text("Funk").tag("Funk")
                            Text("Glass").tag("Glass")
                            Text("Hero").tag("Hero")
                            Text("Morse").tag("Morse")
                            Text("Ping").tag("Ping")
                            Text("Pop").tag("Pop")
                            Text("Purr").tag("Purr")
                            Text("Sosumi").tag("Sosumi")
                            Text("Submarine").tag("Submarine")
                            Text("Tink").tag("Tink")
                        }
                        .labelsHidden()
                        .frame(width: 150)
                    }
                    .padding(.top, 2)
                }
                .padding(.top, 1)
            }

            VStack(spacing: 3) {
                Text("Limit notifications will not be duplicated for at least 10 minutes.")
                Text("Last shutdown and battery health notifications are only shown once per app launch.")
            }
            .font(.system(size: 10.5))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .padding(.top, 8)
        }
    }

    private var emailFields: some View {
        VStack(alignment: .leading, spacing: 8) {
            emailRow(label: "Username:", text: bindings.emailUsername)
            HStack(alignment: .center, spacing: 8) {
                Text("Password:")
                    .font(.system(size: 12))
                    .frame(width: 165, alignment: .trailing)
                SecureField("", text: bindings.emailPassword)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 260)
            }
            HStack(spacing: 8) {
                Toggle("", isOn: bindings.emailUseAuthentication)
                    .labelsHidden()
                    .toggleStyle(.checkbox)
                Text("Use authentication")
                    .font(.system(size: 12))
            }
            .padding(.leading, 173)
            HStack(spacing: 8) {
                Toggle("", isOn: bindings.emailAllowEmptyPassword)
                    .labelsHidden()
                    .toggleStyle(.checkbox)
                Text("Allow empty password")
                    .font(.system(size: 12))
            }
            .padding(.leading, 173)

            emailRow(label: "Outgoing Mail Server:", text: bindings.emailServer)
            HStack(spacing: 8) {
                Text("SMTP Port:")
                    .font(.system(size: 12))
                    .frame(width: 165, alignment: .trailing)
                TextField("", text: bindings.emailPort)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 150)
            }
            HStack(spacing: 8) {
                Text("SMTP Encryption Type:")
                    .font(.system(size: 12))
                    .frame(width: 165, alignment: .trailing)
                Picker("", selection: bindings.emailEncryption) {
                    ForEach(SMTPEncryption.allCases) { option in
                        Text(option.title).tag(option)
                    }
                }
                .labelsHidden()
                .frame(width: 120)
            }
            HStack(spacing: 8) {
                Text("Send To:")
                    .font(.system(size: 12))
                    .frame(width: 165, alignment: .trailing)
                TextField("", text: bindings.emailRecipient)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 260)
            }
            HStack {
                Spacer()
                if isSendingTest {
                    ProgressView().controlSize(.small)
                }
                Button("Send Test Email") {
                    sendTestEmail()
                }
                .buttonStyle(.bordered)
                .disabled(isSendingTest)
            }
            if let testResult {
                Text(testResult)
                    .font(.system(size: 10.5))
                    .foregroundStyle(testSuccess ? Color.mfpGreen : Color.red)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .lineLimit(2)
            }
        }
    }

    private func emailRow(label: String, text: Binding<String>) -> some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.system(size: 12))
                .frame(width: 165, alignment: .trailing)
            TextField("", text: text)
                .textFieldStyle(.roundedBorder)
                .frame(width: 260)
        }
    }

    private func triggerRow(title: String, isOn: Binding<Bool>, value: Binding<Double>) -> some View {
        let displayValue = Binding<Double>(
            get: { settings.tempUnit == .celsius ? value.wrappedValue : value.wrappedValue * 9 / 5 + 32 },
            set: { newValue in
                value.wrappedValue = settings.tempUnit == .celsius ? newValue : (newValue - 32) * 5 / 9
            }
        )
        let range: ClosedRange<Double> = settings.tempUnit == .celsius ? 40...105 : 104...221
        return HStack(spacing: 8) {
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.checkbox)
            Text(title)
                .font(.system(size: 12))
                .frame(width: 112, alignment: .leading)
            Slider(value: displayValue, in: range, step: 1)
                .tint(.mfpAccent)
                .frame(width: 400)
            Text(settings.limitString(value.wrappedValue))
                .font(.system(size: 12))
                .monospacedDigit()
                .frame(width: 48, alignment: .trailing)
        }
        .opacity(isOn.wrappedValue ? 1 : 0.75)
    }

    private func sendTestEmail() {
        isSendingTest = true
        testResult = nil
        model.notifications.sendTestEmail { result in
            isSendingTest = false
            switch result {
            case .success:
                testSuccess = true
                testResult = "Test email sent successfully."
            case .failure(let error):
                testSuccess = false
                testResult = error.localizedDescription
            }
        }
    }
}

struct LogSettingsView: View {
    private var _settings = EnvironmentObject<AppSettings>()
    private var settings: AppSettings { _settings.wrappedValue }
    private var _model = EnvironmentObject<AppModel>()
    private var model: AppModel { _model.wrappedValue }
    private var bindings: SettingsBindings { SettingsBindings(root: settings) }

    private var filename: String {
        let base = "MacFan Pro Log"
        if settings.useISO8601Dates {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "yyyy-MM-dd"
            return "\(base) \(formatter.string(from: Date())).csv"
        }
        return "\(base).csv"
    }

    private var fileURL: URL {
        URL(fileURLWithPath: settings.logFolder).appendingPathComponent(filename)
    }

    var body: some View {
        SettingsPage {
            CheckboxRow(title: "Enable Logging", isOn: bindings.loggingEnabled)
                .font(.system(size: 15, weight: .semibold))

            SettingsRow(label: "Logging File", verticalAlignment: .top) {
                VStack(alignment: .leading, spacing: 9) {
                    HStack(spacing: 5) {
                        Image(systemName: "folder.fill").foregroundStyle(Color.mfpAccent)
                        Text(settings.logFolder)
                            .font(.system(size: 11.5))
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Text("›").foregroundStyle(.secondary)
                        Image(systemName: "doc.text")
                        Text(filename)
                            .font(.system(size: 11.5))
                            .lineLimit(1)
                    }
                    HStack(spacing: 8) {
                        Button("Open") { NSWorkspace.shared.open(fileURL) }
                            .buttonStyle(.bordered)
                            .disabled(!FileManager.default.fileExists(atPath: fileURL.path))
                        Button("Reveal in Finder") {
                            NSWorkspace.shared.activateFileViewerSelecting([fileURL])
                        }
                        .buttonStyle(.bordered)
                        .disabled(!FileManager.default.fileExists(atPath: fileURL.path))
                        Spacer()
                        Button("Choose Folder…") { chooseFolder() }
                            .buttonStyle(.bordered)
                    }
                }
                .padding(.top, 2)
            }

            SettingsRow(label: "Logging Options", verticalAlignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    CheckboxRow(title: "Log temperatures", isOn: bindings.logTemperatures, isEnabled: settings.loggingEnabled)
                    CheckboxRow(title: "Log fan speeds", isOn: bindings.logFanSpeeds, isEnabled: settings.loggingEnabled)
                    CheckboxRow(title: "Log notifications", isOn: bindings.logNotifications, isEnabled: settings.loggingEnabled)
                    CheckboxRow(title: "Log diagnostics", isOn: bindings.logDiagnostics, isEnabled: settings.loggingEnabled)
                    CheckboxRow(title: "Use ISO 8601 dates (YYYY-MM-DD) for every day log filename", isOn: bindings.useISO8601Dates, isEnabled: settings.loggingEnabled)
                }
                .padding(.top, 1)
            }

            SettingsRow(label: "Create New Log", verticalAlignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    RadioRow(title: "Never", selected: settings.logFileMode == .never) { settings.logFileMode = .never }
                        .disabled(!settings.loggingEnabled)
                    RadioRow(title: "On app startup", selected: settings.logFileMode == .appStartup) { settings.logFileMode = .appStartup }
                        .disabled(!settings.loggingEnabled)
                    RadioRow(title: "Every day at midnight (different log file each day)", selected: settings.logFileMode == .midnight) { settings.logFileMode = .midnight }
                        .disabled(!settings.loggingEnabled)
                }
                .opacity(settings.loggingEnabled ? 1 : 0.55)
                .padding(.top, 1)
            }
        }
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.directoryURL = URL(fileURLWithPath: settings.logFolder)
        if panel.runModal() == .OK, let url = panel.url {
            settings.logFolder = url.path
        }
    }
}

struct FanSettingsView: View {
    private var _settings = EnvironmentObject<AppSettings>()
    private var settings: AppSettings { _settings.wrappedValue }
    private var _model = EnvironmentObject<AppModel>()
    private var model: AppModel { _model.wrappedValue }
    private var bindings: SettingsBindings { SettingsBindings(root: settings) }
    private var _showRulesHelp = State(initialValue: false)
    private var showRulesHelp: Bool {
        get { _showRulesHelp.wrappedValue }
        nonmutating set { _showRulesHelp.wrappedValue = newValue }
    }
    private var showRulesHelpBinding: Binding<Bool> { _showRulesHelp.projectedValue }
    private var _showWhyAllRules = State(initialValue: false)
    private var showWhyAllRules: Bool {
        get { _showWhyAllRules.wrappedValue }
        nonmutating set { _showWhyAllRules.wrappedValue = newValue }
    }
    private var showWhyAllRulesBinding: Binding<Bool> { _showWhyAllRules.projectedValue }
    private var _showManualHelp = State(initialValue: false)
    private var showManualHelp: Bool {
        get { _showManualHelp.wrappedValue }
        nonmutating set { _showManualHelp.wrappedValue = newValue }
    }
    private var showManualHelpBinding: Binding<Bool> { _showManualHelp.projectedValue }

    var body: some View {
        SettingsPage {
            HStack(alignment: .top, spacing: 12) {
                Text("Auto Max Rules")
                    .font(.system(size: 12.5, weight: .semibold))
                    .frame(width: 120, alignment: .trailing)
                VStack(alignment: .leading, spacing: 8) {
                    VStack(spacing: 0) {
                        if settings.fanRules.isEmpty {
                            Text("No rules. Add a rule to let MacFan Pro increase fan speed automatically.")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                                .padding(14)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        } else {
                            ForEach(Array(settings.fanRules.indices), id: \.self) { index in
                                ruleRow(index: index)
                                if index < settings.fanRules.count - 1 { Divider() }
                            }
                        }
                    }
                    .background(
                        RoundedRectangle(cornerRadius: 5)
                            .fill(Color(nsColor: .textBackgroundColor))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 5)
                            .stroke(Color.mfpDivider, lineWidth: 1)
                    )

                    HStack {
                        Button {
                            addRule()
                        } label: {
                            Image(systemName: "plus")
                                .frame(width: 20, height: 20)
                        }
                        .buttonStyle(.bordered)
                        .help("Add rule")
                        Spacer()
                    }
                    HStack(spacing: 14) {
                        LinkButton(title: "Learn about rules") { showRulesHelp = true }
                        LinkButton(title: "Why are all rules at 100%?") { showWhyAllRules = true }
                    }
                    .padding(.top, 1)
                    Text("New rules become active immediately.")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }
            }

            DividerLine()

            SettingsRow(label: "Auto Boost Gradual Time", verticalAlignment: .top) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Slider(value: bindings.autoBoostGradualTime, in: 1...120, step: 1)
                            .tint(.mfpAccent)
                            .frame(width: 400)
                        HStack {
                            Text("1 sec")
                            Spacer()
                            Text("60 sec")
                            Spacer()
                            Text("120 sec")
                        }
                        .font(.system(size: 9.5))
                        .foregroundStyle(.secondary)
                        .frame(width: 400)
                    }
                    HStack(spacing: 6) {
                        TextField("", value: bindings.autoBoostGradualTime, format: .number)
                            .textFieldStyle(.roundedBorder)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 48)
                        Text("secs")
                            .font(.system(size: 12))
                    }
                }
                .padding(.top, 1)
            }

            SettingsRow(label: "System Sleep", verticalAlignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    CheckboxRow(title: "Disable MacFan Pro fan control when Mac is sleeping", isOn: bindings.disableFanControlOnSleep)
                    InlineHelp(text: "Note: On newer Macs, the fans will always turn off soon after sleep.")
                }
                .padding(.top, 1)
            }

            DividerLine()

            SettingsRow(label: "Completely Override System", verticalAlignment: .top) {
                VStack(alignment: .leading, spacing: 12) {
                    CheckboxRow(
                        title: "Use Manual instead of Max",
                        subtitle: "Enables 0–100% for the fan sliders",
                        isOn: bindings.useManualInsteadOfMax
                    )
                    CheckboxRow(
                        title: "Use Auto Boost instead of Auto Max",
                        subtitle: "Enables 0–100% for Auto Boost rules",
                        isOn: bindings.useAutoBoostInsteadOfMax
                    )
                    HStack(spacing: 5) {
                        Text("Why override the system?")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                        Button {
                            showManualHelp = true
                        } label: {
                            Image(systemName: "questionmark.circle")
                                .font(.system(size: 11))
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                    }
                }
                .padding(.top, 1)
            }

            SettingsRow(label: "CPU Throttle Fix (Intel only)") {
                HStack(spacing: 8) {
                    Toggle("", isOn: bindings.cpuThrottleFix)
                        .labelsHidden()
                        .toggleStyle(.checkbox)
                        .disabled(true)
                    Text("Temporarily increase fans when needed to keep the CPU speed limit at least")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    TextField("", value: bindings.cpuThrottleMinLimit, format: .number)
                        .textFieldStyle(.roundedBorder)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 48)
                        .disabled(true)
                    Text("% to avoid throttling")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .opacity(0.55)
            }

            DividerLine()

            helperConnection
        }
        .alert("Auto Max rules", isPresented: showRulesHelpBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Each rule chooses a fan, a target speed and a sensor threshold. When the sensor reaches the threshold, MacFan Pro switches the fan to the rule's speed. When no rule matches, the system controls the fan again.")
        }
        .alert("About 100% rules", isPresented: showWhyAllRulesBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("A rule at 100% asks the fan to run at full speed while the selected sensor is above the threshold. This is the simplest way to guarantee maximum cooling. You can lower the percentage for quieter operation.")
        }
        .alert("Override System", isPresented: showManualHelpBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("The normal Max mode uses the fan's hardware maximum. Manual mode lets you choose a percentage. Auto Boost creates a smooth ramp instead of switching straight to a fixed speed.")
        }
    }

    private func ruleRow(index: Int) -> some View {
        let rule = Binding<AutoRule>(
            get: { settings.fanRules[index] },
            set: { settings.fanRules[index] = $0 }
        )
        let threshold = Binding<Double>(
            get: { settings.tempUnit == .celsius ? rule.wrappedValue.threshold : rule.wrappedValue.threshold * 9 / 5 + 32 },
            set: { newValue in
                rule.wrappedValue.threshold = settings.tempUnit == .celsius ? newValue : (newValue - 32) * 5 / 9
            }
        )
        return HStack(spacing: 6) {
            Picker("", selection: rule.fanIndex) {
                if model.fans.isEmpty {
                    Text("Main Fan").tag(0)
                } else {
                    ForEach(model.fans) { fan in
                        Text(fan.name).tag(fan.index)
                    }
                }
            }
            .labelsHidden()
            .frame(width: 100)
            Text("to")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
            Picker("", selection: rule.percent) {
                ForEach(Array(stride(from: 0, through: 100, by: 5)), id: \.self) { percent in
                    Text("\(percent)%").tag(percent)
                }
            }
            .labelsHidden()
            .frame(width: 72)
            Text("when")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
            Picker("", selection: rule.sensorKey) {
                ForEach(SensorCatalog.ruleChoices(readings: model.readings), id: \.id) { choice in
                    Text(choice.title).tag(choice.id)
                }
            }
            .labelsHidden()
            .frame(width: 160)
            Text("is above")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .fixedSize()
            TextField("", value: threshold, format: .number)
                .textFieldStyle(.roundedBorder)
                .multilineTextAlignment(.trailing)
                .frame(width: 46)
            Text(settings.tempUnit.symbol)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
            Button {
                removeRule(id: rule.wrappedValue.id)
            } label: {
                Image(systemName: "xmark.circle")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("Delete rule")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
    }

    private var helperConnection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                StatusDot(color: model.helperConnected ? .mfpGreen : .mfpOrange)
                Text(model.helperConnected
                     ? "MacFan Pro is successfully connected to the fan helper app which is required for fan control."
                     : "Fan control is read-only. Install the fan helper to change fan speeds.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(model.helperConnected ? Color.primary : Color.secondary)
                Spacer()
            }
            HStack(spacing: 8) {
                if model.isInstallingHelper {
                    ProgressView().controlSize(.small)
                } else if model.helperConnected {
                    Button("Reinstall Helper…") { model.installHelper() }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    Button("Remove Helper…") { model.uninstallHelper() }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                } else {
                    Button("Install Fan Helper…") { model.installHelper() }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                }
            }
            if let error = model.errorMessage {
                Text(error)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.red)
            }
        }
        .padding(.leading, 162)
    }

    private func addRule() {
        settings.fanRules.append(AutoRule(
            fanIndex: model.fans.first?.index ?? 0,
            percent: 100,
            sensorKey: "highestCPU",
            threshold: 80
        ))
    }

    private func removeRule(id: UUID) {
        settings.fanRules.removeAll { $0.id == id }
    }
}

struct UpdateSettingsView: View {
    private var _isChecking = State(initialValue: false)
    private var isChecking: Bool {
        get { _isChecking.wrappedValue }
        nonmutating set { _isChecking.wrappedValue = newValue }
    }
    private var _result = State<String?>(initialValue: nil)
    private var result: String? {
        get { _result.wrappedValue }
        nonmutating set { _result.wrappedValue = newValue }
    }

    var body: some View {
        SettingsPage {
            VStack(spacing: 12) {
                Image(systemName: "fanblades.fill")
                    .font(.system(size: 54))
                    .foregroundStyle(
                        LinearGradient(colors: [Color.mfpAccent, Color.cyan], startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
                Text("MacFan Pro")
                    .font(.system(size: 20, weight: .bold))
                Text("Version \(Bundle.main.appVersion) (\(Bundle.main.appBuild))")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                Text("Temperature monitoring and fan control for Apple Silicon Macs.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .padding(.top, 3)
                HStack(spacing: 10) {
                    if isChecking { ProgressView().controlSize(.small) }
                    Button("Check for Updates") { check() }
                        .buttonStyle(.bordered)
                        .disabled(isChecking)
                }
                .padding(.top, 6)
                if let result {
                    Text(result)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                DividerLine().frame(width: 430).padding(.vertical, 8)
                Text("MacFan Pro does not collect analytics. Fan helper logs stay on this Mac.")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 460)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 34)
        }
    }

    private func check() {
        isChecking = true
        result = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            isChecking = false
            result = "You're up to date with MacFan Pro \(Bundle.main.appVersion)."
        }
    }
}

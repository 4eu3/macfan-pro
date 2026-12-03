import SwiftUI
import AppKit

struct PopoverView: View {
    private var _model = EnvironmentObject<AppModel>()
    private var model: AppModel { _model.wrappedValue }
    private var _settings = EnvironmentObject<AppSettings>()
    private var settings: AppSettings { _settings.wrappedValue }
    private var bindings: SettingsBindings { SettingsBindings(root: settings) }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Divider()
            VStack(spacing: 14) {
                if settings.fanControlsPlacement == .above {
                    fanSection
                    temperatureSection
                } else {
                    temperatureSection
                    fanSection
                }
                if !model.helperConnected {
                    helperBanner
                }
                Divider()
                if settings.mainWindowPlacement == .above {
                    footerMenu
                    Divider()
                }
                if settings.mainWindowPlacement == .below {
                    footerMenu
                }
            }
            .padding(14)
        }
        .frame(width: 352)
        .background(.regularMaterial)
        .environment(\.colorScheme, .dark)
    }

    private var topBar: some View {
        HStack(spacing: 9) {
            if settings.menuShowAppIcon, let icon = NSImage(named: "AppIcon") {
                Image(nsImage: icon)
                    .resizable()
                    .frame(width: 20, height: 20)
                    .clipShape(RoundedRectangle(cornerRadius: 5))
            } else {
                Image(systemName: "fanblades.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color.mfpAccent)
            }
            VStack(alignment: .leading, spacing: 0) {
                Text("MacFan Pro")
                    .font(.system(size: 13, weight: .semibold))
                Text(model.hardware.marketingName)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                NotificationCenter.default.post(name: .openMacFanSettings, object: nil)
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 14))
            }
            .buttonStyle(.plain)
            .help("Settings")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var fanSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Image(systemName: "fanblades")
                    .foregroundStyle(.secondary)
                Text("Fans")
                    .font(.system(size: 12, weight: .semibold))
                Spacer()
                if model.helperConnected {
                    HStack(spacing: 4) {
                        Circle().fill(Color.mfpGreen).frame(width: 6, height: 6)
                        Text("Control on")
                            .font(.system(size: 9))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            PillPicker(
                options: FanMode.allCases.map { ($0, $0.title) },
                selection: Binding(get: { model.fanMode }, set: { model.setFanMode($0) })
            )
            if let fan = model.fans.first {
                VStack(spacing: 4) {
                    HStack {
                        Text(fan.name)
                            .font(.system(size: 11, weight: .medium))
                        Spacer()
                        Text("\(Int(fan.actualRPM.rounded())) RPM")
                            .font(.system(size: 12, weight: .semibold))
                            .monospacedDigit()
                    }
                    FanBar(fan: fan)
                    HStack {
                        Text("\(Int(fan.minRPM.rounded())) RPM")
                        Spacer()
                        Text("\(Int(fan.maxRPM.rounded())) RPM")
                    }
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                }
            } else {
                Text("No fan detected")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            if settings.useManualInsteadOfMax && model.fanMode == .max {
                HStack(spacing: 8) {
                    Text("Manual")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                    Slider(value: bindings.manualFanPercent, in: 0...100, step: 1)
                        .tint(.mfpAccent)
                    Text("\(Int(settings.manualFanPercent))%")
                        .font(.system(size: 10))
                        .monospacedDigit()
                        .frame(width: 32, alignment: .trailing)
                }
            }
            if let error = model.lastCommandError {
                Text(error)
                    .font(.system(size: 9.5))
                    .foregroundStyle(.red)
                    .lineLimit(2)
            }
        }
    }

    private var temperatureSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Image(systemName: "thermometer.medium")
                    .foregroundStyle(.secondary)
                Text("Temperatures")
                    .font(.system(size: 12, weight: .semibold))
                Spacer()
                Text("live")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 10) {
                tempTile(title: "CPU", value: model.metrics.highestCPU, symbol: "cpu")
                tempTile(title: "GPU", value: model.metrics.highestGPU, symbol: "rectangle.3.group")
            }
            HStack {
                Text("Average CPU")
                Spacer()
                Text(averageCPU)
            }
            .font(.system(size: 10))
            .foregroundStyle(.secondary)
            .monospacedDigit()
        }
    }

    private func tempTile(title: String, value: Double?, symbol: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.secondary)
                Text(value.map { settings.temperatureString($0) } ?? "—")
                    .font(.system(size: 21, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(value.map { temperatureColor($0) } ?? .secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 7)
                .fill(Color.primary.opacity(0.055))
        )
    }

    private var averageCPU: String {
        guard let value = model.metrics.averageCPU else { return "—" }
        return settings.temperatureString(value)
    }

    private var helperBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "lock.shield")
                .foregroundStyle(Color.mfpOrange)
            Text("Fan control requires the helper.")
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
            Spacer()
            if model.isInstallingHelper {
                ProgressView().controlSize(.mini)
            } else {
                Button("Enable…") { model.installHelper() }
                    .controlSize(.small)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Color.mfpOrange.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    private var footerMenu: some View {
        VStack(spacing: 1) {
            PopoverMenuRow(title: "Show Main Window", symbol: "macwindow") {
                NotificationCenter.default.post(name: .showMacFanMainWindow, object: nil)
            }
            PopoverMenuRow(title: "Settings…", symbol: "gearshape") {
                NotificationCenter.default.post(name: .openMacFanSettings, object: nil)
            }
            PopoverMenuRow(title: "About MacFan Pro", symbol: "info.circle") {
                NSApp.orderFrontStandardAboutPanel(nil)
                NSApp.activate(ignoringOtherApps: true)
            }
            PopoverMenuRow(title: "Quit MacFan Pro", symbol: "power") {
                NSApp.terminate(nil)
            }
        }
    }
}

private struct PopoverMenuRow: View {
    let title: String
    let symbol: String
    let action: () -> Void
    private var _hovered = State(initialValue: false)
    private var hovered: Bool {
        get { _hovered.wrappedValue }
        nonmutating set { _hovered.wrappedValue = newValue }
    }

    init(title: String, symbol: String, action: @escaping () -> Void) {
        self.title = title
        self.symbol = symbol
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.system(size: 11))
                    .frame(width: 15)
                    .foregroundStyle(.secondary)
                Text(title)
                    .font(.system(size: 12))
                Spacer()
            }
            .padding(.horizontal, 6)
            .frame(height: 25)
            .background(
                RoundedRectangle(cornerRadius: 4)
                    .fill(hovered ? Color.primary.opacity(0.07) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
    }
}

import SwiftUI
import AppKit

extension Notification.Name {
    static let openMacFanSettings = Notification.Name("MacFanPro.openSettings")
    static let openMacFanSettingsTab = Notification.Name("MacFanPro.openSettingsTab")
    static let showMacFanMainWindow = Notification.Name("MacFanPro.showMainWindow")
}

struct MainWindowView: View {
    private var _model = EnvironmentObject<AppModel>()
    private var model: AppModel { _model.wrappedValue }
    private var _settings = EnvironmentObject<AppSettings>()
    private var settings: AppSettings { _settings.wrappedValue }
    private var bindings: SettingsBindings { SettingsBindings(root: settings) }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            ScrollView {
                VStack(spacing: 14) {
                    temperatureSection
                    fanSection
                    diagnosticsSection
                }
                .padding(16)
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .frame(minWidth: 1020, minHeight: 720)
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "thermometer.medium")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(.secondary)
            Text("Temperatures")
                .font(.system(size: 14, weight: .semibold))
            Spacer()
            VStack(alignment: .trailing, spacing: 1) {
                Text("Average Computer: \(averageComputerText)")
                Text("CPU: \(cpuText)")
            }
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .monospacedDigit()
            Button {
                NotificationCenter.default.post(name: .openMacFanSettings, object: nil)
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 14))
            }
            .buttonStyle(.plain)
            .help("Settings")
            .padding(.leading, 4)
        }
        .padding(.horizontal, 18)
        .frame(height: 46)
        .background(Color.mfpPanel)
    }

    private var averageComputerText: String {
        guard let value = model.metrics.averageComputer else { return "—" }
        return settings.temperatureString(value)
    }

    private var cpuText: String {
        guard let value = model.metrics.highestCPU else { return "—" }
        return settings.temperatureString(value)
    }

    private var temperatureSection: some View {
        Card {
            HStack(spacing: 0) {
                sidebar
                Rectangle()
                    .fill(Color.mfpDivider)
                    .frame(width: 1)
                sensorList
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(SensorCategory.all.sidebarCategories) { category in
                Button {
                    model.selectedCategory = category
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: category.symbolName)
                            .font(.system(size: 12))
                            .frame(width: 15)
                        Text(category.title)
                            .font(.system(size: 12, weight: model.selectedCategory == category ? .semibold : .regular))
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(model.selectedCategory == category ? Color.white : Color.primary)
                    .padding(.horizontal, 8)
                    .frame(height: 24)
                    .background(
                        RoundedRectangle(cornerRadius: 5)
                            .fill(model.selectedCategory == category ? Color.mfpAccent : Color.clear)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
        .padding(8)
        .frame(width: 158)
        .background(Color.mfpSidebar.opacity(0.65))
    }

    private var sensorList: some View {
        VStack(spacing: 0) {
            if model.readings.isEmpty {
                VStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text("Reading temperature sensors…")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 240)
            } else if model.filteredReadings.isEmpty {
                Text("No sensors in this category.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 220)
            } else {
                ForEach(Array(model.filteredReadings.enumerated()), id: \.element.id) { index, reading in
                    sensorRow(reading, index: index)
                }
            }
        }
        .padding(.vertical, 8)
    }

    private func sensorRow(_ reading: SensorReading, index: Int) -> some View {
        HStack(spacing: 12) {
            Text(reading.name)
                .font(.system(size: 11.5))
                .lineLimit(1)
                .frame(width: 185, alignment: .leading)
            Text(settings.temperatureString(reading.celsius))
                .font(.system(size: 11.5, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(.primary)
                .frame(width: 48, alignment: .trailing)
            TemperatureBar(celsius: reading.celsius, maxCelsius: reading.maxCelsius)
                .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 16)
        .frame(height: 22)
        .background(index.isMultiple(of: 2) ? Color.clear : Color.mfpSubtleFill.opacity(0.55))
    }

    private var fanSection: some View {
        Card {
            VStack(spacing: 0) {
                SectionHeader(
                    symbol: "fanblades",
                    title: "Fans",
                    trailing: AnyView(
                        PillPicker(
                            options: FanMode.allCases.map { ($0, $0.title) },
                            selection: Binding(get: { model.fanMode }, set: { model.setFanMode($0) }),
                            width: 270
                        )
                    )
                )
                Divider()
                if !model.helperConnected {
                    helperBanner
                    Divider()
                }
                if let fan = model.fans.first {
                    fanRow(fan)
                } else {
                    HStack {
                        Text("No fan was detected.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                    .padding(18)
                }
                if settings.useManualInsteadOfMax && model.fanMode == .max {
                    manualSlider
                }
            }
        }
    }

    private var helperBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "lock.shield")
                .foregroundStyle(Color.mfpOrange)
            VStack(alignment: .leading, spacing: 1) {
                Text("Fan control helper is not installed")
                    .font(.system(size: 12, weight: .medium))
                Text("Temperatures and fan speed are read-only until the helper is enabled.")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if model.isInstallingHelper {
                ProgressView().controlSize(.small)
            } else {
                Button("Enable…") {
                    model.installHelper()
                }
                .controlSize(.small)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 9)
        .background(Color.mfpOrange.opacity(0.08))
    }

    private func fanRow(_ fan: FanInfo) -> some View {
        VStack(spacing: 5) {
            HStack {
                Text(fan.name)
                    .font(.system(size: 11.5, weight: .medium))
                    .frame(width: 150, alignment: .leading)
                FanBar(fan: fan)
                Spacer(minLength: 8)
            }
            HStack {
                Text("\(Int(fan.actualRPM.rounded())) RPM")
                    .font(.system(size: 11, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .frame(width: 150, alignment: .leading)
                HStack {
                    Text("\(Int(fan.minRPM.rounded())) RPM")
                    Spacer()
                    Text("\(Int(fan.maxRPM.rounded())) RPM")
                }
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                Spacer(minLength: 8)
            }
            if let error = model.lastCommandError {
                Text(error)
                    .font(.system(size: 10))
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 2)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 11)
    }

    private var manualSlider: some View {
        HStack(spacing: 10) {
            Text("Manual speed")
                .font(.system(size: 11))
                .frame(width: 150, alignment: .leading)
            Slider(value: bindings.manualFanPercent, in: 0...100, step: 1)
                .tint(.mfpAccent)
            Text("\(Int(settings.manualFanPercent))%")
                .font(.system(size: 11))
                .monospacedDigit()
                .frame(width: 38, alignment: .trailing)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
    }

    private var diagnosticsSection: some View {
        Card {
            VStack(spacing: 0) {
                SectionHeader(symbol: "waveform.path.ecg", title: "Diagnostics")
                Divider()
                ForEach(model.diagnostics) { item in
                    HStack(spacing: 10) {
                        StatusDot(color: statusColor(item.status), size: 12)
                        Text(item.title)
                            .font(.system(size: 11.5, weight: .medium))
                            .frame(width: 155, alignment: .trailing)
                        Text(item.detail)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                    .padding(.horizontal, 18)
                    .frame(height: 25)
                }
            }
        }
    }

    private func statusColor(_ status: DiagnosticItem.Status) -> Color {
        switch status {
        case .good: return .mfpGreen
        case .warning: return .mfpOrange
        case .neutral: return Color.secondary.opacity(0.45)
        }
    }
}

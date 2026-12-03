import SwiftUI
import AppKit

extension Color {
    static let mfpAccent = Color(red: 0.00, green: 0.48, blue: 1.00)
    static let mfpGreen = Color(red: 0.20, green: 0.78, blue: 0.35)
    static let mfpOrange = Color(red: 1.00, green: 0.58, blue: 0.00)
    static let mfpRed = Color(red: 1.00, green: 0.23, blue: 0.19)
    static let mfpPanel = Color(nsColor: .controlBackgroundColor)
    static let mfpSidebar = Color(nsColor: .underPageBackgroundColor)
    static let mfpDivider = Color.primary.opacity(0.10)
    static let mfpSubtleFill = Color.primary.opacity(0.055)
}

func temperatureColor(_ celsius: Double) -> Color {
    if celsius >= 85 { return .mfpRed }
    if celsius >= 70 { return .mfpOrange }
    return .mfpGreen
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.mfpPanel)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(Color.mfpDivider, lineWidth: 1)
            )
    }
}

struct SectionHeader: View {
    let symbol: String
    let title: String
    var trailing: AnyView?

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 18)
            Text(title)
                .font(.system(size: 14, weight: .semibold))
            Spacer()
            if let trailing { trailing }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
    }
}

struct TemperatureBar: View {
    let celsius: Double
    let maxCelsius: Double

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let fraction = min(1, max(0, celsius / 100))
            let maxFraction = min(1, max(0, maxCelsius / 100))
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                    .fill(Color.primary.opacity(0.10))
                RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                    .fill(LinearGradient(colors: [Color.mfpGreen.opacity(0.92), Color.mfpGreen], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(2, width * fraction))
                Rectangle()
                    .fill(Color.primary.opacity(0.45))
                    .frame(width: 1, height: 11)
                    .offset(x: min(width - 2, max(0, width * maxFraction)))
            }
        }
        .frame(height: 11)
    }
}

struct FanBar: View {
    let fan: FanInfo

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let range = max(1, fan.maxRPM - fan.minRPM)
            let fraction = min(1, max(0, (fan.actualRPM - fan.minRPM) / range))
            let targetFraction = min(1, max(0, (fan.targetRPM - fan.minRPM) / range))
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 2.5)
                    .fill(Color.primary.opacity(0.09))
                RoundedRectangle(cornerRadius: 2.5)
                    .fill(LinearGradient(colors: [Color.mfpAccent.opacity(0.75), Color.mfpAccent], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(2, width * fraction))
                Rectangle()
                    .fill(Color.primary.opacity(0.35))
                    .frame(width: 1, height: 11)
                    .offset(x: min(width - 2, max(0, width * targetFraction)))
            }
        }
        .frame(height: 11)
    }
}

struct StatusDot: View {
    let color: Color
    var size: CGFloat = 12

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: size, height: size)
            .overlay(Circle().stroke(Color.black.opacity(0.08), lineWidth: 0.5))
    }
}

struct SettingsRow<Content: View>: View {
    let label: String
    var labelWidth: CGFloat = 155
    var verticalAlignment: VerticalAlignment = .firstTextBaseline
    @ViewBuilder var content: Content

    var body: some View {
        HStack(alignment: verticalAlignment, spacing: 14) {
            Text(label)
                .font(.system(size: 13, weight: .semibold))
                .multilineTextAlignment(.trailing)
                .frame(width: labelWidth, alignment: .trailing)
            content
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct CheckboxRow: View {
    let title: String
    var subtitle: String?
    private var _isOn: Binding<Bool>
    private var isOn: Bool {
        get { _isOn.wrappedValue }
        nonmutating set { _isOn.wrappedValue = newValue }
    }
    var isEnabled: Bool = true

    init(title: String, subtitle: String? = nil, isOn: Binding<Bool>, isEnabled: Bool = true) {
        self.title = title
        self.subtitle = subtitle
        self._isOn = isOn
        self.isEnabled = isEnabled
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Toggle("", isOn: _isOn)
                .labelsHidden()
                .toggleStyle(.checkbox)
                .disabled(!isEnabled)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13))
                    .foregroundStyle(isEnabled ? .primary : .secondary)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .opacity(isEnabled ? 1 : 0.55)
    }
}

struct RadioRow: View {
    let title: String
    var subtitle: String?
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 8) {
                ZStack {
                    Circle()
                        .stroke(selected ? Color.mfpAccent : Color.secondary.opacity(0.45), lineWidth: 1)
                        .frame(width: 15, height: 15)
                    if selected {
                        Circle()
                            .fill(Color.mfpAccent)
                            .frame(width: 9, height: 9)
                    }
                }
                .padding(.top, 1)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 13))
                        .foregroundStyle(.primary)
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct PillPicker<T: Hashable>: View {
    let options: [(value: T, title: String)]
    private var _selection: Binding<T>
    private var selection: T {
        get { _selection.wrappedValue }
        nonmutating set { _selection.wrappedValue = newValue }
    }
    var width: CGFloat? = nil

    init(options: [(value: T, title: String)], selection: Binding<T>, width: CGFloat? = nil) {
        self.options = options
        self._selection = selection
        self.width = width
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                Button {
                    selection = option.value
                } label: {
                    Text(option.title)
                        .font(.system(size: 12, weight: selection == option.value ? .semibold : .regular))
                        .foregroundStyle(selection == option.value ? Color.white : Color.primary)
                        .padding(.horizontal, 14)
                        .frame(height: 26)
                        .frame(maxWidth: .infinity)
                        .background(
                            RoundedRectangle(cornerRadius: 5)
                                .fill(selection == option.value ? Color.mfpAccent : Color.clear)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(
            RoundedRectangle(cornerRadius: 7)
                .fill(Color.primary.opacity(0.075))
        )
        .frame(width: width)
    }
}

struct SettingsTabButton: View {
    let symbol: String
    let title: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 20, weight: .regular))
                    .frame(height: 23)
                Text(title)
                    .font(.system(size: 11))
            }
            .foregroundStyle(selected ? Color.mfpAccent : Color.secondary)
            .frame(width: 78, height: 59)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(selected ? Color.mfpAccent.opacity(0.09) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct MFPSlider: View {
    private var _value: Binding<Double>
    private var value: Double {
        get { _value.wrappedValue }
        nonmutating set { _value.wrappedValue = newValue }
    }
    let range: ClosedRange<Double>
    var step: Double = 1
    var leftLabel: String?
    var midLabel: String?
    var rightLabel: String?
    var width: CGFloat = 360

    init(value: Binding<Double>, range: ClosedRange<Double>, step: Double = 1, leftLabel: String? = nil, midLabel: String? = nil, rightLabel: String? = nil, width: CGFloat = 360) {
        self._value = value
        self.range = range
        self.step = step
        self.leftLabel = leftLabel
        self.midLabel = midLabel
        self.rightLabel = rightLabel
        self.width = width
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Slider(value: _value, in: range, step: step)
                .tint(.mfpAccent)
                .frame(width: width)
            if leftLabel != nil || midLabel != nil || rightLabel != nil {
                HStack {
                    Text(leftLabel ?? "")
                    Spacer()
                    Text(midLabel ?? "")
                    Spacer()
                    Text(rightLabel ?? "")
                }
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .frame(width: width)
            }
        }
    }
}

struct InlineHelp: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct SettingsPage<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                content
            }
            .padding(.horizontal, 34)
            .padding(.vertical, 26)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

struct DividerLine: View {
    var body: some View {
        Rectangle()
            .fill(Color.mfpDivider)
            .frame(height: 1)
    }
}

struct LinkButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12))
                .foregroundStyle(Color.mfpAccent)
                .underline()
        }
        .buttonStyle(.plain)
    }
}

struct ShortcutRecorderButton: View {
    private var _shortcut: Binding<HotKeyShortcut>
    private var shortcut: HotKeyShortcut {
        get { _shortcut.wrappedValue }
        nonmutating set { _shortcut.wrappedValue = newValue }
    }
    private var _isRecording = State(initialValue: false)
    private var isRecording: Bool {
        get { _isRecording.wrappedValue }
        nonmutating set { _isRecording.wrappedValue = newValue }
    }
    private var _monitor = State<Any?>(initialValue: nil)
    private var monitor: Any? {
        get { _monitor.wrappedValue }
        nonmutating set { _monitor.wrappedValue = newValue }
    }

    init(shortcut: Binding<HotKeyShortcut>) {
        self._shortcut = shortcut
    }

    var body: some View {
        Button {
            isRecording ? stopRecording() : startRecording()
        } label: {
            Text(isRecording ? "Press a shortcut…" : shortcut.displayString)
                .font(.system(size: 12))
                .frame(minWidth: 115)
                .padding(.vertical, 3)
        }
        .buttonStyle(.bordered)
        .onDisappear(perform: stopRecording)
    }

    private func startRecording() {
        guard !isRecording else { return }
        isRecording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 {
                stopRecording()
                return nil
            }
            let modifiers = carbonModifiers(from: event.modifierFlags)
            guard modifiers != 0 else {
                NSSound.beep()
                return nil
            }
            shortcut = HotKeyShortcut(keyCode: UInt32(event.keyCode), modifiers: modifiers)
            stopRecording()
            return nil
        }
    }

    private func stopRecording() {
        isRecording = false
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
    }

    private func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var result: UInt32 = 0
        if flags.contains(.command) { result |= 256 }
        if flags.contains(.shift) { result |= 512 }
        if flags.contains(.option) { result |= 2048 }
        if flags.contains(.control) { result |= 4096 }
        return result
    }
}

extension Bundle {
    var appVersion: String {
        (object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "1.0"
    }

    var appBuild: String {
        (object(forInfoDictionaryKey: "CFBundleVersion") as? String) ?? "1"
    }
}


@dynamicMemberLookup
struct SettingsBindings {
    let root: AppSettings

    subscript<T>(dynamicMember keyPath: ReferenceWritableKeyPath<AppSettings, T>) -> Binding<T> {
        Binding(
            get: { root[keyPath: keyPath] },
            set: { root[keyPath: keyPath] = $0 }
        )
    }
}

import AppKit
import SwiftUI
import Combine

final class StatusItemController: NSObject, NSPopoverDelegate {
    private let model: AppModel
    private let settings: AppSettings
    private let statusItem: NSStatusItem
    private let popover = NSPopover()
    private var popoverHostingController: NSViewController?
    private var cancellables = Set<AnyCancellable>()
    private var contextMenu: NSMenu?

    init(model: AppModel, settings: AppSettings) {
        self.model = model
        self.settings = settings
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        configureStatusItem()
        configurePopover()
        observeChanges()
        updateTitle()
    }

    private func configureStatusItem() {
        guard let button = statusItem.button else { return }
        button.target = self
        button.action = #selector(statusItemClicked(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        button.imagePosition = .noImage
        button.alignment = .center
        button.cell?.wraps = true
        button.cell?.isScrollable = false
        button.toolTip = "MacFan Pro — CPU and GPU temperatures, fan speed"
    }

    private func configurePopover() {
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
        popover.appearance = NSAppearance(named: .darkAqua)
        let root = PopoverView()
            .environmentObject(model)
            .environmentObject(settings)
            .environment(\.colorScheme, .dark)
        let hosting = NSHostingController(rootView: root)
        hosting.view.appearance = NSAppearance(named: .darkAqua)
        popover.contentViewController = hosting
        popoverHostingController = hosting
        hosting.view.layoutSubtreeIfNeeded()
        let fitting = hosting.view.fittingSize
        popover.contentSize = NSSize(width: 352, height: max(1, fitting.height))
    }

    private func observeChanges() {
        model.$lastUpdated
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.updateTitle() }
            .store(in: &cancellables)

        settings.objectWillChange
            .debounce(for: .milliseconds(80), scheduler: RunLoop.main)
            .sink { [weak self] _ in self?.updateTitle() }
            .store(in: &cancellables)

        model.$fans
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.updateTitle() }
            .store(in: &cancellables)

        model.objectWillChange
            .merge(with: settings.objectWillChange)
            .debounce(for: .milliseconds(120), scheduler: RunLoop.main)
            .sink { [weak self] _ in self?.updatePopoverSize() }
            .store(in: &cancellables)
    }

    private func updatePopoverSize() {
        DispatchQueue.main.async { [weak self] in
            guard let self, let view = self.popoverHostingController?.view else { return }
            view.layoutSubtreeIfNeeded()
            let fitting = view.fittingSize
            guard fitting.height > 1 else { return }
            let newSize = NSSize(width: 352, height: ceil(fitting.height))
            if abs(self.popover.contentSize.height - newSize.height) > 1 ||
                abs(self.popover.contentSize.width - newSize.width) > 1 {
                self.popover.contentSize = newSize
            }
        }
    }

    @objc private func statusItemClicked(_ sender: Any?) {
        if let event = NSApp.currentEvent, event.type == .rightMouseUp {
            showContextMenu()
        } else {
            togglePopover()
        }
    }

    func togglePopover() {
        if popover.isShown {
            closePopover()
        } else {
            showPopover()
        }
    }

    func showPopover() {
        guard let button = statusItem.button else { return }
        model.refresh()
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        button.highlight(true)
        updatePopoverSize()
    }

    func closePopover() {
        popover.performClose(nil)
        statusItem.button?.highlight(false)
    }

    func popoverDidClose(_ notification: Notification) {
        statusItem.button?.highlight(false)
    }

    private func showContextMenu() {
        guard let button = statusItem.button else { return }
        let menu = NSMenu()
        menu.addItem(withTitle: "Show Main Window", action: #selector(showMainWindow), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit MacFan Pro", action: #selector(quit), keyEquivalent: "q").target = self
        contextMenu = menu
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.height + 4), in: button)
        contextMenu = nil
    }

    @objc private func showMainWindow() {
        NotificationCenter.default.post(name: .showMacFanMainWindow, object: nil)
    }

    @objc private func showSettings() {
        NotificationCenter.default.post(name: .openMacFanSettings, object: nil)
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    private func updateTitle() {
        guard let button = statusItem.button else { return }
        let primary = model.primaryTemperature
        let secondary = model.secondaryTemperature
        let fan = model.fans.first
        let primaryString = primary.map { temperatureToken($0) } ?? "—"
        let secondaryString = secondary.map { temperatureToken($0) } ?? "—"
        let fanString: String? = settings.menuShowFan ? fanToken(fan) : nil

        var tokens: [(String, NSColor)] = []
        if settings.menuShowTemperature, let primary {
            tokens.append((primaryString, menuColor(for: primary)))
        }
        if settings.menuShowSecondTemperature, let secondary {
            tokens.append((secondaryString, menuColor(for: secondary)))
        }

        let primaryFont = NSFont.monospacedDigitSystemFont(ofSize: settings.menuUseSmallerFont ? 8.5 : 9.5, weight: settings.menuTextOrder == .vertical ? .regular : .medium)
        let attributed = NSMutableAttributedString()
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineSpacing = -1
        let baseAttributes: [NSAttributedString.Key: Any] = [
            .font: primaryFont,
            .foregroundColor: NSColor.labelColor,
            .paragraphStyle: paragraph
        ]

        func append(_ string: String, color: NSColor, font: NSFont? = nil) {
            var attrs = baseAttributes
            attrs[.foregroundColor] = color
            if let font { attrs[.font] = font }
            attributed.append(NSAttributedString(string: string, attributes: attrs))
        }

        if settings.menuTextOrder == .vertical {
            if !tokens.isEmpty {
                for (index, token) in tokens.enumerated() {
                    if index > 0 { append(" ", color: .labelColor) }
                    append(token.0, color: token.1)
                }
            }
            if let fanString {
                if !tokens.isEmpty { append("\n", color: .labelColor) }
                append(fanString, color: .labelColor, font: NSFont.monospacedDigitSystemFont(ofSize: settings.menuUseSmallerFont ? 8 : 9, weight: .regular))
            }
        } else {
            var pieces: [(String, NSColor)] = tokens
            if let fanString { pieces.append((fanString, .labelColor)) }
            for (index, piece) in pieces.enumerated() {
                if index > 0 { append(" / ", color: .tertiaryLabelColor) }
                append(piece.0, color: piece.1)
            }
        }

        if attributed.length == 0 {
            button.attributedTitle = NSAttributedString(string: "")
            button.image = NSImage(systemSymbolName: "fanblades.fill", accessibilityDescription: "MacFan Pro")
            button.imagePosition = .imageOnly
        } else {
            button.image = nil
            button.imagePosition = .noImage
            button.attributedTitle = attributed
        }
        button.toolTip = "MacFan Pro\nCPU \(model.metrics.highestCPU.map { settings.temperatureString($0) } ?? "—") · GPU \(model.metrics.highestGPU.map { settings.temperatureString($0) } ?? "—")\nFan \(fan.map { "\(Int($0.actualRPM.rounded())) RPM" } ?? "—")"
    }

    private func temperatureToken(_ celsius: Double) -> String {
        if settings.menuUseShorterTitles {
            return "\(Int(settings.converted(celsius).rounded()))"
        }
        return settings.shortTemperatureString(celsius)
    }

    private func fanToken(_ fan: FanInfo?) -> String {
        guard let fan else { return "— RPM" }
        let rpm = Int(fan.actualRPM.rounded())
        return settings.menuUseShorterTitles ? "\(rpm)" : "\(rpm) RPM"
    }

    private func menuColor(for celsius: Double) -> NSColor {
        guard settings.menuUseColors else { return .labelColor }
        if celsius >= 85 { return .systemRed }
        if celsius >= 70 { return .systemOrange }
        return .labelColor
    }
}

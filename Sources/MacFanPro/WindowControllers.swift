import AppKit
import SwiftUI

final class MainWindowController: NSWindowController {
    private let model: AppModel
    private let settings: AppSettings
    private var windowCreated = false

    init(model: AppModel, settings: AppSettings) {
        self.model = model
        self.settings = settings
        let root = MainWindowView()
            .environmentObject(model)
            .environmentObject(settings)
        let hosting = NSHostingController(rootView: root)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1180, height: 900), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = model.hardware.marketingName
        window.titlebarAppearsTransparent = false
        window.minSize = NSSize(width: 1050, height: 700)
        window.contentViewController = hosting
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.fullScreenPrimary]
        super.init(window: window)
        window.setContentSize(NSSize(width: 1180, height: 850))
        window.center()
        windowCreated = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func showWindowAndActivate() {
        guard let window else { return }
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
    }
}

final class SettingsWindowController: NSWindowController {
    private let model: AppModel
    private let settings: AppSettings

    init(model: AppModel, settings: AppSettings) {
        self.model = model
        self.settings = settings
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 820, height: 760), styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        window.title = "MacFan Pro Settings"
        window.isReleasedWhenClosed = false
        window.center()
        window.setFrameAutosaveName("MacFanProSettingsWindow")
        super.init(window: window)
        setContent(tab: .application)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setContent(tab: SettingsTab) {
        guard let window else { return }
        let root = SettingsRootView(initialTab: tab)
            .environmentObject(model)
            .environmentObject(settings)
        window.contentViewController = NSHostingController(rootView: root)
    }

    func show(tab: SettingsTab? = nil) {
        guard let window else { return }
        if let tab {
            setContent(tab: tab)
        } else if window.contentViewController == nil {
            setContent(tab: .application)
        }
        NSApp.setActivationPolicy(settings.runMode == .background ? .accessory : .regular)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
    }
}

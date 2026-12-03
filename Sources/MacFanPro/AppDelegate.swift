import AppKit
import Combine
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var settings: AppSettings!
    private var model: AppModel!
    private var mainWindowController: MainWindowController!
    private var settingsWindowController: SettingsWindowController!
    private var statusItemController: StatusItemController!
    private var hotKeyManager: HotKeyManager!
    private var cancellables = Set<AnyCancellable>()
    private var notificationObservers: [NSObjectProtocol] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        settings = AppSettings()
        model = AppModel(settings: settings)
        buildMainMenu()

        mainWindowController = MainWindowController(model: model, settings: settings)
        settingsWindowController = SettingsWindowController(model: model, settings: settings)
        statusItemController = StatusItemController(model: model, settings: settings)
        hotKeyManager = HotKeyManager(
            settings: settings,
            onShowWindow: { [weak self] in
                self?.showMainWindow()
            },
            onToggleMenu: { [weak self] in
                self?.statusItemController.togglePopover()
            }
        )

        notificationObservers.append(NotificationCenter.default.addObserver(forName: .showMacFanMainWindow, object: nil, queue: .main) { [weak self] _ in
            self?.showMainWindow()
        })
        notificationObservers.append(NotificationCenter.default.addObserver(forName: .openMacFanSettings, object: nil, queue: .main) { [weak self] notification in
            let tab = (notification.userInfo?["tab"] as? String).flatMap(SettingsTab.init(rawValue:))
            self?.showSettings(tab: tab)
        })

        settings.$runMode
            .receive(on: RunLoop.main)
            .sink { [weak self] mode in
                self?.apply(runMode: mode)
            }
            .store(in: &cancellables)

        model.start()
        apply(runMode: settings.runMode)

        let arguments = CommandLine.arguments
        let showSettingsAtLaunch: SettingsTab? = {
            if let index = arguments.firstIndex(of: "--tab"), arguments.indices.contains(index + 1) {
                return SettingsTab(rawValue: arguments[index + 1])
            }
            if arguments.contains("--settings") { return .application }
            return nil
        }()

        if !arguments.contains("--no-window") && settings.runMode == RunMode.normal {
            showMainWindow()
        }
        if let tab = showSettingsAtLaunch {
            showSettings(tab: tab)
        }
        if arguments.contains("--popover") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
                self?.statusItemController.showPopover()
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        model?.shutdown()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMainWindow()
        return true
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        model?.checkHelper(attempt: 0)
    }

    @objc private func showMainWindow() {
        guard mainWindowController != nil else { return }
        if settings.runMode == .background {
            NSApp.setActivationPolicy(.accessory)
        } else {
            NSApp.setActivationPolicy(.regular)
        }
        mainWindowController.showWindowAndActivate()
    }

    func showSettings(tab: SettingsTab? = nil) {
        settingsWindowController.show(tab: tab)
    }

    @objc private func showSettingsFromMenu() {
        showSettings(tab: nil)
    }

    private func apply(runMode: RunMode) {
        NSApp.setActivationPolicy(runMode == .background ? .accessory : .regular)
        if runMode == RunMode.normal {
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    private func buildMainMenu() {
        let mainMenu = NSMenu()

        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu(title: "MacFan Pro")
        appMenuItem.submenu = appMenu
        appMenu.addItem(withTitle: "About MacFan Pro", action: #selector(showAbout), keyEquivalent: "").target = self
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Settings…", action: #selector(showSettingsFromMenu), keyEquivalent: ",").target = self
        appMenu.addItem(.separator())
        let hide = appMenu.addItem(withTitle: "Hide MacFan Pro", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        hide.target = NSApp
        let hideOthers = appMenu.addItem(withTitle: "Hide Others", action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        hideOthers.target = NSApp
        let showAll = appMenu.addItem(withTitle: "Show All", action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        showAll.target = NSApp
        appMenu.addItem(.separator())
        let quit = appMenu.addItem(withTitle: "Quit MacFan Pro", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp

        let editMenuItem = NSMenuItem()
        mainMenu.addItem(editMenuItem)
        let editMenu = NSMenu(title: "Edit")
        editMenuItem.submenu = editMenu
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        let windowMenuItem = NSMenuItem()
        mainMenu.addItem(windowMenuItem)
        let windowMenu = NSMenu(title: "Window")
        windowMenuItem.submenu = windowMenu
        windowMenu.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowMenu.addItem(withTitle: "Zoom", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        NSApp.windowsMenu = windowMenu

        let helpMenuItem = NSMenuItem()
        mainMenu.addItem(helpMenuItem)
        let helpMenu = NSMenu(title: "Help")
        helpMenuItem.submenu = helpMenu
        helpMenu.addItem(withTitle: "MacFan Pro Help", action: #selector(showHelp), keyEquivalent: "?").target = self

        NSApp.mainMenu = mainMenu
    }

    @objc private func showAbout() {
        let credits = NSAttributedString(
            string: "Temperature monitoring and fan control for Apple Silicon Macs.\nVersion \(Bundle.main.appVersion) (\(Bundle.main.appBuild))",
            attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor]
        )
        NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func showHelp() {
        let alert = NSAlert()
        alert.messageText = "MacFan Pro"
        alert.informativeText = "The menu bar item shows CPU and GPU temperatures and fan speed. Click it for fan controls and a live dashboard.\n\nFan control requires installing the privileged fan helper. Temperatures can always be read without it."
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
}

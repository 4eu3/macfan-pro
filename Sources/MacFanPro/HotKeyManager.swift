import Foundation
import Carbon
import Combine

final class HotKeyManager {
    private var showWindowRef: EventHotKeyRef?
    private var toggleMenuRef: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?
    private var cancellables = Set<AnyCancellable>()
    private let signature: OSType = 0x4D465052 // 'MFPR'
    private var onShowWindow: () -> Void = {}
    private var onToggleMenu: () -> Void = {}

    init(settings: AppSettings, onShowWindow: @escaping () -> Void, onToggleMenu: @escaping () -> Void) {
        self.onShowWindow = onShowWindow
        self.onToggleMenu = onToggleMenu
        installHandler()
        registerAll(settings: settings)
        Publishers.CombineLatest4(
            settings.$showWindowHotKey,
            settings.$showWindowHotKeyEnabled,
            settings.$toggleMenuHotKey,
            settings.$toggleMenuHotKeyEnabled
        )
        .debounce(for: .milliseconds(100), scheduler: RunLoop.main)
        .sink { [weak self, weak settings] _ in
            guard let self, let settings else { return }
            self.registerAll(settings: settings)
        }
        .store(in: &cancellables)
    }

    deinit {
        unregisterAll()
        if let eventHandler { RemoveEventHandler(eventHandler) }
    }

    private func installHandler() {
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let userData = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetApplicationEventTarget(), { _, event, userData -> OSStatus in
            guard let event, let userData else { return noErr }
            var hotKeyID = EventHotKeyID()
            let status = GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hotKeyID
            )
            guard status == noErr else { return status }
            let manager = Unmanaged<HotKeyManager>.fromOpaque(userData).takeUnretainedValue()
            manager.handle(id: hotKeyID.id)
            return noErr
        }, 1, &eventType, userData, &eventHandler)
    }

    private func handle(id: UInt32) {
        switch id {
        case 1: onShowWindow()
        case 2: onToggleMenu()
        default: break
        }
    }

    private func registerAll(settings: AppSettings) {
        unregisterAll()
        if settings.showWindowHotKeyEnabled {
            register(settings.showWindowHotKey, id: 1, ref: &showWindowRef)
        }
        if settings.toggleMenuHotKeyEnabled {
            register(settings.toggleMenuHotKey, id: 2, ref: &toggleMenuRef)
        }
    }

    private func register(_ shortcut: HotKeyShortcut, id: UInt32, ref: inout EventHotKeyRef?) {
        let eventHotKeyID = EventHotKeyID(signature: signature, id: id)
        let status = RegisterEventHotKey(
            shortcut.keyCode,
            shortcut.modifiers,
            eventHotKeyID,
            GetApplicationEventTarget(),
            0,
            &ref
        )
        if status != noErr {
            // Another app may already own this shortcut. Keep the old value in preferences.
            ref = nil
        }
        _ = eventHotKeyID
    }

    private func unregisterAll() {
        if let showWindowRef { UnregisterEventHotKey(showWindowRef) }
        if let toggleMenuRef { UnregisterEventHotKey(toggleMenuRef) }
        showWindowRef = nil
        toggleMenuRef = nil
    }
}

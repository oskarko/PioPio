import Carbon.HIToolbox
import PioPioCore

/// System-wide hot key (Carbon). Does not require the Accessibility permission.
@MainActor
final class HotKey {
    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    fileprivate let action: () -> Void

    /// Returns nil when the preset is `.off` or another app already owns the shortcut.
    init?(preset: HotKeyPreset, action: @escaping () -> Void) {
        guard let keyCode = preset.keyCode else { return nil }
        self.action = action
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                 eventKind: UInt32(kEventHotKeyPressed))
        let context = Unmanaged.passUnretained(self).toOpaque()
        let handlerStatus = InstallEventHandler(GetApplicationEventTarget(), { _, _, userData in
            guard let userData else { return noErr }
            let hotKey = Unmanaged<HotKey>.fromOpaque(userData).takeUnretainedValue()
            MainActor.assumeIsolated { hotKey.action() }
            return noErr
        }, 1, &spec, context, &handlerRef)
        guard handlerStatus == noErr else { return nil }
        let id = EventHotKeyID(signature: OSType(0x5049_4F50), id: 1) // 'PIOP'
        let status = RegisterEventHotKey(UInt32(keyCode), UInt32(preset.carbonModifiers), id,
                                         GetApplicationEventTarget(), 0, &hotKeyRef)
        guard status == noErr else {
            invalidate()
            return nil
        }
    }

    isolated deinit {
        // The Carbon handler holds an unretained pointer to self: never leave it registered.
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        if let handlerRef { RemoveEventHandler(handlerRef) }
    }

    /// Unregisters the shortcut.
    func invalidate() {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        if let handlerRef { RemoveEventHandler(handlerRef) }
        hotKeyRef = nil
        handlerRef = nil
    }
}

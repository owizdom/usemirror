import Carbon.HIToolbox
import AppKit

final class HotKeyManager {
    static let shared = HotKeyManager()

    private var summonHotKey: EventHotKeyRef?
    private var pasteHotKey: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?

    fileprivate var onSummon: (() -> Void)?
    fileprivate var onSmartPaste: (() -> Void)?

    private init() {}

    func register(onSummon: @escaping () -> Void, onSmartPaste: @escaping () -> Void) {
        unregister()
        self.onSummon = onSummon
        self.onSmartPaste = onSmartPaste

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, eventRef, _ -> OSStatus in
                var hotKeyID = EventHotKeyID()
                GetEventParameter(
                    eventRef,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hotKeyID
                )
                DispatchQueue.main.async {
                    if hotKeyID.id == 1 {
                        HotKeyManager.shared.onSummon?()
                    } else if hotKeyID.id == 2 {
                        HotKeyManager.shared.onSmartPaste?()
                    }
                }
                return noErr
            },
            1,
            &eventType,
            nil,
            &eventHandler
        )

        // ⇧⌘M for summon
        let summonID = EventHotKeyID(signature: 0x4D525252, id: 1) // 'MRRR'
        RegisterEventHotKey(
            UInt32(kVK_ANSI_M),
            UInt32(cmdKey | shiftKey),
            summonID,
            GetApplicationEventTarget(),
            0,
            &summonHotKey
        )

        // ⇧⌘⏎ for smart paste
        let pasteID = EventHotKeyID(signature: 0x4D525252, id: 2)
        RegisterEventHotKey(
            UInt32(kVK_Return),
            UInt32(cmdKey | shiftKey),
            pasteID,
            GetApplicationEventTarget(),
            0,
            &pasteHotKey
        )
    }

    func unregister() {
        if let ref = summonHotKey {
            UnregisterEventHotKey(ref)
            summonHotKey = nil
        }
        if let ref = pasteHotKey {
            UnregisterEventHotKey(ref)
            pasteHotKey = nil
        }
        if let handler = eventHandler {
            RemoveEventHandler(handler)
            eventHandler = nil
        }
    }
}

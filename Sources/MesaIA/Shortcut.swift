import AppKit
import Carbon.HIToolbox

/// Register one system shortcut. No event tap or global keystroke listener is installed.
@MainActor
final class Shortcut {
    private var key: EventHotKeyRef?
    private var handler: EventHandlerRef?
    var active: Bool { key != nil }

    func enable() -> Bool {
        if active { return true }
        var type = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, _ -> OSStatus in
                var id = EventHotKeyID()
                let result = GetEventParameter(
                    event, EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID), nil,
                    MemoryLayout<EventHotKeyID>.size, nil, &id)
                guard result == noErr, id.signature == 0x4D53_4941, id.id == 3 else {
                    return OSStatus(eventNotHandledErr)
                }
                DispatchQueue.main.async { (NSApp.delegate as? Controller)?.arrange() }
                return noErr
            }, 1, &type, nil, &handler)
        guard status == noErr else { return false }
        let result = RegisterEventHotKey(
            UInt32(kVK_ANSI_3), UInt32(controlKey | optionKey | cmdKey),
            EventHotKeyID(signature: 0x4D53_4941, id: 3),
            GetApplicationEventTarget(), 0, &key)
        if result != noErr { disable() }
        return active
    }

    func disable() {
        if let key { UnregisterEventHotKey(key) }
        if let handler { RemoveEventHandler(handler) }
        key = nil
        handler = nil
    }
}

import Carbon.HIToolbox

final class HotKeys {
    private var refs: [EventHotKeyRef] = []
    private var handler: EventHandlerRef?
    private(set) var conflicts: [String] = []
    private let run: (UInt32) -> Void

    init(run: @escaping (UInt32) -> Void) {
        self.run = run
        let target = GetApplicationEventTarget()
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(target, { _, event, context in
            guard let context else { return OSStatus(eventNotHandledErr) }
            var key = EventHotKeyID()
            let result = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                           nil, MemoryLayout<EventHotKeyID>.size, nil, &key)
            guard result == noErr, key.signature == 0x4D47454D else { return OSStatus(eventNotHandledErr) }
            Unmanaged<HotKeys>.fromOpaque(context).takeUnretainedValue().run(key.id)
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)
        for (id, code, modifiers, label) in [
            (1, kVK_Space, optionKey, "⌥Space"),
            (2, kVK_ANSI_2, cmdKey | shiftKey, "⇧⌘2"),
            (3, kVK_ANSI_3, cmdKey | shiftKey, "⇧⌘3"),
        ] {
            var ref: EventHotKeyRef?
            let key = EventHotKeyID(signature: 0x4D47454D, id: UInt32(id))
            if status == noErr, RegisterEventHotKey(UInt32(code), UInt32(modifiers), key, target, 0, &ref) == noErr, let ref {
                refs.append(ref)
            } else { conflicts.append(label) }
        }
    }

    deinit {
        for ref in refs { UnregisterEventHotKey(ref) }
        if let handler { RemoveEventHandler(handler) }
    }
}

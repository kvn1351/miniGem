import Carbon.HIToolbox

final class HotKeys {
    private var refs: [EventHotKeyRef] = []
    private var handler: EventHandlerRef?
    private var handlerStatus: OSStatus = noErr
    private var currentBindings: [(id: UInt32, action: ShortcutAction, combo: KeyCombo)] = []
    private var isSuspended = false
    private(set) var conflicts: [ShortcutAction: String] = [:]
    private let run: (UInt32) -> Void

    init(bindings: [(id: UInt32, action: ShortcutAction, combo: KeyCombo)], run: @escaping (UInt32) -> Void) {
        self.run = run
        let target = GetApplicationEventTarget()
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        handlerStatus = InstallEventHandler(target, { _, event, context in
            guard let context else { return OSStatus(eventNotHandledErr) }
            var key = EventHotKeyID()
            let result = GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &key
            )
            guard result == noErr, key.signature == 0x4D47454D else { return OSStatus(eventNotHandledErr) }
            Unmanaged<HotKeys>.fromOpaque(context).takeUnretainedValue().run(key.id)
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)
        reload(bindings: bindings)
    }

    @discardableResult
    func reload(bindings: [(id: UInt32, action: ShortcutAction, combo: KeyCombo)]) -> [ShortcutAction: String] {
        currentBindings = bindings
        unregisterAll()
        conflicts = [:]
        guard !isSuspended else { return conflicts }
        registerCurrent()
        return conflicts
    }

    func suspend() {
        guard !isSuspended else { return }
        isSuspended = true
        unregisterAll()
    }

    @discardableResult
    func resume() -> [ShortcutAction: String] {
        guard isSuspended else { return conflicts }
        isSuspended = false
        unregisterAll()
        conflicts = [:]
        registerCurrent()
        return conflicts
    }

    private func registerCurrent() {
        let target = GetApplicationEventTarget()
        for binding in currentBindings {
            var ref: EventHotKeyRef?
            let key = EventHotKeyID(signature: 0x4D47454D, id: binding.id)
            if handlerStatus == noErr,
               RegisterEventHotKey(binding.combo.keyCode, binding.combo.carbonModifiers, key, target, 0, &ref) == noErr,
               let ref {
                refs.append(ref)
            } else {
                conflicts[binding.action] = binding.combo.displayString
            }
        }
    }

    private func unregisterAll() {
        for ref in refs {
            UnregisterEventHotKey(ref)
        }
        refs.removeAll()
    }

    deinit {
        unregisterAll()
        if let handler { RemoveEventHandler(handler) }
    }
}

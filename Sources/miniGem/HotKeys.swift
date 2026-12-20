import Carbon.HIToolbox

@MainActor
final class HotKeys {
    private static let signature: OSType = 0x4D47454D // 'MGEM'

    private var refs: [EventHotKeyRef] = []
    private var actionByID: [UInt32: ShortcutAction] = [:]
    private var handler: EventHandlerRef?
    private var handlerInstalled = false
    private var currentBindings: [(id: UInt32, action: ShortcutAction, combo: KeyCombo)] = []
    private var isSuspended = false
    private(set) var conflicts: [ShortcutAction: String] = [:]
    private let run: @MainActor (ShortcutAction) -> Void

    init(
        bindings: [(id: UInt32, action: ShortcutAction, combo: KeyCombo)],
        run: @escaping @MainActor (ShortcutAction) -> Void
    ) {
        self.run = run
        let target = GetApplicationEventTarget()
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(target, { _, event, context in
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
            guard result == noErr, key.signature == HotKeys.signature else { return OSStatus(eventNotHandledErr) }
            let box = Unmanaged<HotKeys>.fromOpaque(context).takeUnretainedValue()
            let keyID = key.id
            Task { @MainActor in
                box.dispatch(id: keyID)
            }
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)
        handlerInstalled = (status == noErr)
        reload(bindings: bindings)
    }

    private func dispatch(id: UInt32) {
        guard let action = actionByID[id] else { return }
        run(action)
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
        guard handlerInstalled else { return }
        let target = GetApplicationEventTarget()
        actionByID.removeAll()
        for binding in currentBindings {
            var ref: EventHotKeyRef?
            let key = EventHotKeyID(signature: Self.signature, id: binding.id)
            if RegisterEventHotKey(binding.combo.keyCode, binding.combo.carbonModifiers, key, target, 0, &ref) == noErr,
               let ref {
                refs.append(ref)
                actionByID[binding.id] = binding.action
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
        actionByID.removeAll()
    }

    deinit {
        for ref in refs {
            UnregisterEventHotKey(ref)
        }
        if let handler { RemoveEventHandler(handler) }
    }
}

#if os(macOS)
    import Carbon.HIToolbox
    import Foundation

    /// A system-wide keyboard shortcut (Carbon `RegisterEventHotKey`, the API macOS offers for this).
    /// Used for quick capture (`specs/ux_design.md` §2); the handler runs on the main thread.
    public final class GlobalHotKey: @unchecked Sendable {
        private var hotKeyRef: EventHotKeyRef?
        private var handlerRef: EventHandlerRef?
        private let handler: @MainActor () -> Void
        private static let signature: OSType = 0x4D49_4E41  // "MINA"

        /// - Parameters: `keyCode` a virtual key code (for example `kVK_Space`), `modifiers` Carbon modifier flags.
        public init?(keyCode: Int, modifiers: Int, handler: @escaping @MainActor () -> Void) {
            self.handler = handler
            var eventType = EventTypeSpec(
                eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            let callback: EventHandlerUPP = { _, _, userData in
                guard let userData else { return noErr }
                let hotKey = Unmanaged<GlobalHotKey>.fromOpaque(userData).takeUnretainedValue()
                DispatchQueue.main.async { MainActor.assumeIsolated { hotKey.handler() } }
                return noErr
            }
            let selfPointer = Unmanaged.passUnretained(self).toOpaque()
            guard
                InstallEventHandler(GetApplicationEventTarget(), callback, 1, &eventType, selfPointer, &handlerRef)
                    == noErr
            else { return nil }
            let id = EventHotKeyID(signature: Self.signature, id: 1)
            guard
                RegisterEventHotKey(UInt32(keyCode), UInt32(modifiers), id, GetApplicationEventTarget(), 0, &hotKeyRef)
                    == noErr
            else { return nil }
        }

        deinit {
            if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
            if let handlerRef { RemoveEventHandler(handlerRef) }
        }

        /// ⌃⌥Space, the default quick capture shortcut.
        public static let quickCapture = (keyCode: kVK_Space, modifiers: controlKey | optionKey)
    }
#endif

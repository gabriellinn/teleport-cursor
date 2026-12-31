import AppKit
import Carbon.HIToolbox

struct Shortcut: Codable, Equatable {
    var keyCode: UInt32
    var modifiers: UInt32
    var keyName: String

    static let standard = Shortcut(keyCode: UInt32(kVK_ANSI_T),
                                   modifiers: UInt32(controlKey | optionKey),
                                   keyName: "T")

    /// `nil` if the combination would get in the way of normal typing.
    init?(event: NSEvent) {
        let flags = event.modifierFlags
        var mods = 0
        if flags.contains(.control) { mods |= controlKey }
        if flags.contains(.option) { mods |= optionKey }
        if flags.contains(.shift) { mods |= shiftKey }
        if flags.contains(.command) { mods |= cmdKey }

        let code = Int(event.keyCode)
        let function = Self.functionKeys[code]
        guard function != nil || mods & (controlKey | optionKey | cmdKey) != 0 else { return nil }

        let letter = event.characters(byApplyingModifiers: [])?
            .trimmingCharacters(in: .whitespacesAndNewlines.union(.controlCharacters)).uppercased()
        keyCode = UInt32(code)
        modifiers = UInt32(mods)
        keyName = function ?? Self.specialKeys[code]
            ?? (letter?.isEmpty == false ? letter! : "Key \(code)")
    }

    private init(keyCode: UInt32, modifiers: UInt32, keyName: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.keyName = keyName
    }

    var label: String {
        let m = Int(modifiers)
        return (m & controlKey != 0 ? "⌃" : "") + (m & optionKey != 0 ? "⌥" : "")
            + (m & shiftKey != 0 ? "⇧" : "") + (m & cmdKey != 0 ? "⌘" : "") + keyName
    }

    private static let key = "shortcut"

    static func load() -> Shortcut {
        UserDefaults.standard.data(forKey: key)
            .flatMap { try? JSONDecoder().decode(Shortcut.self, from: $0) } ?? standard
    }

    func save() {
        UserDefaults.standard.set(try? JSONEncoder().encode(self), forKey: Self.key)
    }

    private static let functionKeys: [Int: String] = [
        kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5",
        kVK_F6: "F6", kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10",
        kVK_F11: "F11", kVK_F12: "F12", kVK_F13: "F13", kVK_F14: "F14", kVK_F15: "F15",
        kVK_F16: "F16", kVK_F17: "F17", kVK_F18: "F18", kVK_F19: "F19", kVK_F20: "F20",
    ]

    private static let specialKeys: [Int: String] = [
        kVK_Space: "Space", kVK_Return: "↩", kVK_Tab: "⇥", kVK_Delete: "⌫",
        kVK_ForwardDelete: "⌦", kVK_Escape: "⎋", kVK_LeftArrow: "←", kVK_RightArrow: "→",
        kVK_UpArrow: "↑", kVK_DownArrow: "↓", kVK_Home: "↖", kVK_End: "↘",
        kVK_PageUp: "⇞", kVK_PageDown: "⇟",
    ]
}

/// Global shortcut through Carbon: does not require the Accessibility permission.
final class GlobalShortcut {
    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private let action: () -> Void

    init(action: @escaping () -> Void) {
        self.action = action
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                 eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, context in
            Unmanaged<GlobalShortcut>.fromOpaque(context!).takeUnretainedValue().action()
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }

    deinit {
        deactivate()
        if let handler { RemoveEventHandler(handler) }
    }

    @discardableResult
    func activate(_ shortcut: Shortcut) -> Bool {
        deactivate()
        let id = EventHotKeyID(signature: 0x54_43_55_52, id: 1) // "TCUR"
        return RegisterEventHotKey(shortcut.keyCode, shortcut.modifiers, id,
                                   GetApplicationEventTarget(), 0, &hotKey) == noErr
    }

    func deactivate() {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        hotKey = nil
    }
}

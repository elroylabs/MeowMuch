import AppKit
import Carbon.HIToolbox

/// A key combination such as ⌃⌥S.
struct Shortcut: Codable, Equatable {
    /// Hardware key code.
    var keyCode: UInt32
    /// Modifier flags in the format Carbon's hotkey API expects.
    var modifiers: UInt32
    /// The key's name as shown to the user, e.g. "S".
    var keyLabel: String

    /// "⌃⌥S"
    var displayString: String {
        var text = ""
        if modifiers & UInt32(controlKey) != 0 { text += "⌃" }
        if modifiers & UInt32(optionKey) != 0 { text += "⌥" }
        if modifiers & UInt32(shiftKey) != 0 { text += "⇧" }
        if modifiers & UInt32(cmdKey) != 0 { text += "⌘" }
        return text + keyLabel
    }
}

extension Shortcut {
    /// Builds a shortcut from a key press. Returns nil without ⌃, ⌥ or ⌘, since
    /// that would take over an ordinary typing key in every app.
    init?(event: NSEvent) {
        let flags = event.modifierFlags
        guard !flags.isDisjoint(with: [.control, .option, .command]) else { return nil }

        var modifiers = 0
        if flags.contains(.control) { modifiers |= controlKey }
        if flags.contains(.option) { modifiers |= optionKey }
        if flags.contains(.shift) { modifiers |= shiftKey }
        if flags.contains(.command) { modifiers |= cmdKey }

        self.init(
            keyCode: UInt32(event.keyCode),
            modifiers: UInt32(modifiers),
            keyLabel: Self.label(for: event))
    }

    private static func label(for event: NSEvent) -> String {
        switch Int(event.keyCode) {
        case kVK_Space: return "Space"
        case kVK_Return: return "↩"
        case kVK_Tab: return "⇥"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        default: break
        }
        // Function keys arrive as private-use characters: F1 is U+F704, F2 is U+F705...
        let characters = event.characters(byApplyingModifiers: []) ?? ""
        if let scalar = characters.unicodeScalars.first, (0xF704...0xF726).contains(scalar.value) {
            return "F\(scalar.value - 0xF703)"
        }
        return characters.isEmpty ? "Key \(event.keyCode)" : characters.uppercased()
    }
}

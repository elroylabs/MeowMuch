import Carbon.HIToolbox
import Combine
import Foundation

enum HotkeyAction: UInt32, CaseIterable, Identifiable {
    case startPause = 1
    case lap = 2
    case playPause = 3
    case nextTrack = 4
    case previousTrack = 5

    static let stopwatchActions: [HotkeyAction] = [.startPause, .lap]
    static let musicActions: [HotkeyAction] = [.playPause, .nextTrack, .previousTrack]

    var id: UInt32 { rawValue }

    var title: String {
        switch self {
        case .startPause: "Start / pause"
        case .lap: "Lap"
        case .playPause: "Play / pause"
        case .nextTrack: "Next song"
        case .previousTrack: "Previous song"
        }
    }

    /// Letters rather than arrow keys: window managers often use ⌃⌥ with the arrows.
    var defaultShortcut: Shortcut {
        let modifiers = UInt32(controlKey | optionKey)
        switch self {
        case .startPause:
            return Shortcut(keyCode: UInt32(kVK_ANSI_S), modifiers: modifiers, keyLabel: "S")
        case .lap:
            return Shortcut(keyCode: UInt32(kVK_ANSI_L), modifiers: modifiers, keyLabel: "L")
        case .playPause:
            return Shortcut(keyCode: UInt32(kVK_ANSI_P), modifiers: modifiers, keyLabel: "P")
        case .nextTrack:
            return Shortcut(keyCode: UInt32(kVK_ANSI_N), modifiers: modifiers, keyLabel: "N")
        case .previousTrack:
            return Shortcut(keyCode: UInt32(kVK_ANSI_B), modifiers: modifiers, keyLabel: "B")
        }
    }

    fileprivate var storageKey: String { "hotkey.\(rawValue)" }
}

/// Registers system-wide keyboard shortcuts.
///
/// This uses Carbon's `RegisterEventHotKey`. It's old, but it's still the supported
/// way to do this, and unlike watching all key presses it needs no permission.
@MainActor
final class HotkeyCenter: ObservableObject {
    /// Current shortcuts. A missing entry means that shortcut is turned off.
    @Published private(set) var shortcuts: [HotkeyAction: Shortcut] = [:]
    /// Shortcuts macOS refused to register.
    @Published private(set) var failedActions: Set<HotkeyAction> = []

    /// Called when a shortcut is pressed in any app.
    var onTrigger: ((HotkeyAction) -> Void)?

    private var registered: [EventHotKeyRef] = []
    private static let signature: OSType = 0x49534C44  // "ISLD"

    init() {
        for action in HotkeyAction.allCases {
            shortcuts[action] = Self.load(action)
        }
        installHandler()
        resume()
    }

    /// Changes a shortcut, or turns it off with nil.
    /// If another action already uses that combination, changes nothing and returns that action.
    @discardableResult
    func set(_ shortcut: Shortcut?, for action: HotkeyAction) -> HotkeyAction? {
        if let shortcut {
            let conflict = shortcuts.first { other, existing in
                other != action
                    && existing.keyCode == shortcut.keyCode
                    && existing.modifiers == shortcut.modifiers
            }
            if let conflict { return conflict.key }
        }
        shortcuts[action] = shortcut
        // Empty data means "turned off", as opposed to "never changed".
        let data = shortcut.flatMap { try? JSONEncoder().encode($0) } ?? Data()
        UserDefaults.standard.set(data, forKey: action.storageKey)
        resume()
        return nil
    }

    /// Stops listening, so Settings can record a combination that's in use.
    func suspend() {
        registered.forEach { UnregisterEventHotKey($0) }
        registered.removeAll()
    }

    /// Registers every current shortcut afresh.
    func resume() {
        suspend()
        var failed: Set<HotkeyAction> = []
        // In a fixed order, so a combination the user chose for an older action wins
        // over the same combination arriving as a newer action's default.
        for action in HotkeyAction.allCases {
            guard let shortcut = shortcuts[action] else { continue }
            var ref: EventHotKeyRef?
            let status = RegisterEventHotKey(
                shortcut.keyCode, shortcut.modifiers,
                EventHotKeyID(signature: Self.signature, id: action.rawValue),
                GetApplicationEventTarget(), 0, &ref)
            if status == noErr, let ref {
                registered.append(ref)
            } else {
                failed.insert(action)
            }
        }
        failedActions = failed
    }

    private static func load(_ action: HotkeyAction) -> Shortcut? {
        guard let data = UserDefaults.standard.data(forKey: action.storageKey) else {
            return action.defaultShortcut
        }
        return try? JSONDecoder().decode(Shortcut.self, from: data)
    }

    private func installHandler() {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        // A C callback can't capture variables, so `self` is passed as a raw pointer.
        // That's safe because HotkeyCenter lives as long as the app.
        let context = Unmanaged.passUnretained(self).toOpaque()

        InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            var hotkeyID = EventHotKeyID()
            let status = GetEventParameter(
                event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                nil, MemoryLayout<EventHotKeyID>.size, nil, &hotkeyID)
            guard status == noErr, let context,
                  let action = HotkeyAction(rawValue: hotkeyID.id) else {
                return OSStatus(eventNotHandledErr)
            }
            let center = Unmanaged<HotkeyCenter>.fromOpaque(context).takeUnretainedValue()
            // Carbon delivers hotkey events on the main thread.
            MainActor.assumeIsolated { center.onTrigger?(action) }
            return noErr
        }, 1, &eventType, context, nil)
    }
}

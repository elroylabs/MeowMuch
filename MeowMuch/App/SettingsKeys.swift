import Foundation

/// UserDefaults keys, with their default values registered at launch.
enum SettingsKey {
    /// Seconds the pointer must rest on the island before it expands.
    static let hoverDelay = "hoverDelay"
    /// Show an island on every display, or only the built-in one.
    static let showOnAllDisplays = "showOnAllDisplays"

    /// Which `LiveActivity` wins when both are going.
    static let activityPriority = "activityPriority"

    /// Whether the cat lives in the island.
    static let showsPet = "showsPet"

    /// Whether to remember what you copy. Off until you turn it on.
    static let clipboardHistory = "clipboardHistory"

    /// The color of the island's icons, as "#RRGGBB".
    static let iconColor = "iconColor"

    /// Which `AssistantProvider`'s tasks to show.
    static let assistantProvider = "assistantProvider"

    static let defaults: [String: Any] = [
        hoverDelay: 0.15,
        showOnAllDisplays: false,
        activityPriority: "stopwatch",
        showsPet: true,
    ]
}

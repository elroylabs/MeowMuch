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

    static let defaults: [String: Any] = [
        hoverDelay: 0.15,
        showOnAllDisplays: false,
        activityPriority: "stopwatch",
        showsPet: true,
    ]
}

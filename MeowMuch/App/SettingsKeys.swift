import Foundation

/// UserDefaults keys, with their default values registered at launch.
enum SettingsKey {
    /// Seconds the pointer must rest on the island before it expands.
    static let hoverDelay = "hoverDelay"
    /// Show an island on every display, or only the built-in one.
    static let showOnAllDisplays = "showOnAllDisplays"

    /// Whether to show a notice when the charger is plugged in or out.
    static let chargerNotice = "chargerNotice"
    /// Whether to flash the island's outline when the battery is low, and from which percentage.
    static let batteryWarning = "batteryWarning"
    static let batteryWarningLevel = "batteryWarningLevel"

    /// Whether the cat lives in the island.
    static let showsPet = "showsPet"
    /// Which `CatBreed` it is.
    static let catBreed = "catBreed"

    /// Whether to remember what you copy. Off until you turn it on.
    static let clipboardHistory = "clipboardHistory"

    /// The color of the island's icons, as "#RRGGBB".
    static let iconColor = "iconColor"

    /// Which `AssistantProvider`'s tasks to show.
    static let assistantProvider = "assistantProvider"

    /// Whether to ask GitHub about new versions once a day.
    static let checksForUpdates = "checksForUpdates"
    static let lastUpdateCheck = "lastUpdateCheck"
    /// The newest version GitHub had, and the last one you were told about.
    static let foundUpdate = "foundUpdate"
    static let seenUpdate = "seenUpdate"

    static let defaults: [String: Any] = [
        hoverDelay: 0.15,
        showOnAllDisplays: false,
        showsPet: true,
    ]
}

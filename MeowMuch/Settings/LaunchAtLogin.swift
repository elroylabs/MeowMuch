import Combine
import Foundation
import ServiceManagement

/// Adds MeowMuch to, or removes it from, the Mac's login items.
///
/// macOS keeps the setting, and it can also be changed in System Settings, so this
/// always asks macOS for the current state instead of saving its own copy.
@MainActor
final class LaunchAtLogin: ObservableObject {
    @Published private(set) var status = SMAppService.mainApp.status
    @Published private(set) var errorMessage: String?

    /// On, or waiting for approval in System Settings.
    var isEnabled: Bool { status == .enabled || status == .requiresApproval }
    var needsApproval: Bool { status == .requiresApproval }

    /// macOS remembers where the app was. Xcode's build folder is a poor place for that,
    /// because cleaning the project deletes it.
    let isInstalled = Bundle.main.bundlePath.contains("/Applications/")

    func set(_ enabled: Bool) {
        errorMessage = nil
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        refresh()
        // Registering can report an error just because it still needs approval.
        if needsApproval { errorMessage = nil }
    }

    func refresh() {
        status = SMAppService.mainApp.status
    }

    func openSystemSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}

import AppKit

enum SystemSettings {
    /// Opens a page of System Settings › Privacy & Security.
    static func open(_ page: String) {
        let address = "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?\(page)"
        if let url = URL(string: address) { NSWorkspace.shared.open(url) }
    }
}

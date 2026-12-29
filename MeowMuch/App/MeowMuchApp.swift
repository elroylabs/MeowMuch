import SwiftUI

/// App entry point.
///
/// MeowMuch has no Dock icon (`LSUIElement = YES` in the build settings). The only
/// visible UI is the island over the notch plus a small menu bar icon.
@main
struct MeowMuchApp: App {
    /// AppKit delegate that owns the notch windows (SwiftUI can't create NSPanels itself).
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra("MeowMuch", systemImage: "rectangle.topthird.inset.filled") {
            MenuBarContent(openSettings: appDelegate.settingsWindow.show)
        }
    }
}

/// The dropdown menu shown when clicking the menu bar icon.
private struct MenuBarContent: View {
    let openSettings: () -> Void

    var body: some View {
        Button("Settings…", action: openSettings)
            .keyboardShortcut(",")

        Divider()

        Button("Quit MeowMuch") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}

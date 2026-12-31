import AppKit
import SwiftUI

/// The one Settings window, opened from the gear in the island or the menu bar icon.
///
/// SwiftUI's own Settings scene can only be opened from inside a SwiftUI scene, which the
/// island isn't, so this is an ordinary window that anything can open.
@MainActor
final class SettingsWindow {
    private let appModel: AppModel
    private let hotkeys: HotkeyCenter
    private var window: NSWindow?
    private var closeObserver: NSObjectProtocol?

    init(appModel: AppModel, hotkeys: HotkeyCenter) {
        self.appModel = appModel
        self.hotkeys = hotkeys
    }

    func show() {
        appModel.updates.markSeen()
        let window = window ?? makeWindow()
        self.window = window
        if !window.isVisible { center(window) }

        // MeowMuch is never the active app by itself, so bring the window forward.
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
    }

    private func makeWindow() -> NSWindow {
        let content = NSHostingController(rootView: SettingsView(appModel: appModel, hotkeys: hotkeys))
        let window = NSWindow(contentViewController: content)
        window.title = "MeowMuch Settings"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.isReleasedWhenClosed = false
        // Open on the desktop you're using, not the one it was last on.
        window.collectionBehavior = .moveToActiveSpace

        // The icon color picker should open on the wheel, and not outlive this window.
        NSColorPanel.setPickerMode(.wheel)
        closeObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification, object: window, queue: .main
        ) { _ in
            MainActor.assumeIsolated {
                if NSColorPanel.sharedColorPanelExists { NSColorPanel.shared.close() }
            }
        }
        return window
    }

    /// Centers the window on the screen the pointer is on.
    private func center(_ window: NSWindow) {
        window.layoutIfNeeded()
        let pointer = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(pointer, $0.frame, false) } ?? .main
        guard let area = screen?.visibleFrame else { return }
        window.setFrameOrigin(NSPoint(
            x: area.midX - window.frame.width / 2,
            y: max(area.minY, area.midY - window.frame.height / 2)))
    }
}

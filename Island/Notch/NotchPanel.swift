import AppKit

/// A borderless, transparent panel that floats above the menu bar and never
/// takes keyboard focus away from the app you're using.
final class NotchPanel: NSPanel {
    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            // .nonactivatingPanel: clicking it doesn't activate Island.
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false)

        isFloatingPanel = true
        // The menu bar sits at .mainMenu, so go a few levels above it.
        level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]

        backgroundColor = .clear
        isOpaque = false
        hasShadow = false  // SwiftUI draws the shadow when expanded
        isMovable = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        acceptsMouseMovedEvents = true

        // Start fully click-through. NotchWindowController turns mouse events
        // back on only while the pointer is over the island itself.
        ignoresMouseEvents = true
    }

    // Never become key or main, so the active app keeps keyboard focus.
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    // AppKit normally pushes windows below the menu bar; we want to sit on it.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }
}

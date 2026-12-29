import AppKit

/// A borderless, transparent panel that floats above the menu bar and doesn't
/// take keyboard focus from the app you're using, except to type a to-do.
final class NotchPanel: NSPanel {
    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            // .nonactivatingPanel: clicking it doesn't activate MeowMuch.
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false)

        isFloatingPanel = true
        // Clicking a button doesn't need the keyboard; clicking a text box does.
        becomesKeyOnlyIfNeeded = true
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

    /// Invisible while a video is full screen. The panel stays in place, because macOS can
    /// lose it for good if it's ordered back in just as a full-screen Space closes.
    var isHiddenForVideo = false {
        didSet { alphaValue = isHiddenForVideo ? 0 : 1 }
    }

    /// On only while there's something to type in.
    var allowsTyping = false {
        didSet { if !allowsTyping, isKeyWindow { giveBackKeyboard() } }
    }

    // Normally never key, so the active app keeps keyboard focus.
    override var canBecomeKey: Bool { allowsTyping }
    override var canBecomeMain: Bool { false }

    /// Hiding the panel for an instant is how macOS hands the keyboard back to the
    /// window you were using.
    private func giveBackKeyboard() {
        makeFirstResponder(nil)
        orderOut(nil)
        orderFrontRegardless()
    }

    // AppKit normally pushes windows below the menu bar; we want to sit on it.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }
}

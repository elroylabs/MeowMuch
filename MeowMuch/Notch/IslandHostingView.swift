import SwiftUI

/// Hosts the SwiftUI island inside the panel and reports mouse movement over it.
final class IslandHostingView<Content: View>: NSHostingView<Content> {
    /// Called whenever the pointer moves over, enters, or leaves the panel.
    var onMouseActivity: (() -> Void)?

    private var trackingArea: NSTrackingArea?

    // Let the first click hit buttons directly, even though the panel is never key.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea { removeTrackingArea(trackingArea) }
        // .activeAlways: get events even though MeowMuch is never the active app.
        let area = NSTrackingArea(
            rect: .zero,
            options: [.activeAlways, .mouseMoved, .mouseEnteredAndExited, .inVisibleRect],
            owner: self, userInfo: nil)
        addTrackingArea(area)
        trackingArea = area
    }

    override func mouseMoved(with event: NSEvent) {
        super.mouseMoved(with: event)
        onMouseActivity?()
    }

    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        onMouseActivity?()
    }

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        onMouseActivity?()
    }
}

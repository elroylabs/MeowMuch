import AppKit

/// Where the notch is on a given screen and how big it is, in screen coordinates
/// (AppKit coordinates: origin at bottom-left, y grows upward).
struct NotchGeometry {
    /// Size of the physical notch, or of the fake one on displays without a notch.
    let notchSize: CGSize
    /// Horizontal center of the notch.
    let centerX: CGFloat
    /// Top edge of the screen (the island hangs down from here).
    let screenTop: CGFloat
    /// False on external displays and Macs without a notch.
    let hasPhysicalNotch: Bool

    init(screen: NSScreen) {
        let frame = screen.frame
        screenTop = frame.maxY

        // On notched Macs, safeAreaInsets.top is the notch height, and the two
        // "auxiliary" areas are the usable menu bar space on each side of it.
        // Whatever width they don't cover is the notch.
        if screen.safeAreaInsets.top > 0,
           let left = screen.auxiliaryTopLeftArea,
           let right = screen.auxiliaryTopRightArea {
            let width = frame.width - left.width - right.width
            notchSize = CGSize(width: width, height: screen.safeAreaInsets.top)
            centerX = frame.minX + left.width + width / 2
            hasPhysicalNotch = true
        } else {
            // No notch: draw a fake pill the height of the menu bar.
            let menuBarHeight = frame.maxY - screen.visibleFrame.maxY
            let height = menuBarHeight > 0 ? min(menuBarHeight, 32) : 24
            notchSize = CGSize(width: 180, height: height)
            centerX = frame.midX
            hasPhysicalNotch = false
        }
    }
}

extension NSScreen {
    var displayID: CGDirectDisplayID? {
        deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
    }

    /// True for the laptop's own screen.
    var isBuiltIn: Bool {
        guard let id = displayID else { return false }
        return CGDisplayIsBuiltin(id) != 0
    }
}

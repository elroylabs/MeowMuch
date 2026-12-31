import SwiftUI

/// All sizes and the shared animation, in one place so they're easy to tweak.
enum IslandMetrics {
    /// The iPhone-like spring used for every island transition.
    static let spring = Animation.spring(response: 0.35, dampingFraction: 0.8)

    /// How far the compact "wings" stick out on each side of the notch.
    static let wingWidth: CGFloat = 80
    /// The assistant's and Calendar's wings are wider, to fit a name.
    static let namedWingWidth: CGFloat = 150

    /// With a clock and music, the cat moves between the sides, so each needs room for it.
    static let sharedWingWidth: CGFloat = 122

    static func wingWidth(for activity: LiveActivity) -> CGFloat {
        switch activity {
        case .assistant, .calendar, .charger: namedWingWidth
        case .clockAndMusic: sharedWingWidth
        case .music, .stopwatch, .timer: wingWidth
        }
    }

    /// Small wings for the cat's nap, when nothing else is going on.
    static let petWingWidth: CGFloat = 38

    /// Radius of the compact island's top flares, which take up the wings' outer edge.
    static let compactTopRadius: CGFloat = 6
    /// Extra height below the notch for the assistant's progress bar.
    static let assistantBarHeight: CGFloat = 9
    /// Height of the expanded content area below the notch row.
    static let expandedContentHeight: CGFloat = 150
    static let expandedMinWidth: CGFloat = 620
    /// Room around the island for its drop shadow.
    static let shadowPadding: CGFloat = 24
    /// Extra hover area around the island so edges aren't twitchy.
    static let hitMargin: CGFloat = 6

    static func expandedSize(for geometry: NotchGeometry) -> CGSize {
        let width = max(expandedMinWidth, geometry.notchSize.width + 2 * wingWidth + 40)
        return CGSize(width: width, height: geometry.notchSize.height + expandedContentHeight)
    }

    /// The panel is always big enough for the expanded island plus its shadow.
    static func panelSize(for geometry: NotchGeometry) -> CGSize {
        let expanded = expandedSize(for: geometry)
        return CGSize(
            width: expanded.width + 2 * shadowPadding,
            height: expanded.height + shadowPadding)
    }
}

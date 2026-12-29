import SwiftUI

/// The compact "live activity": a wing on each side of the notch.
struct CompactView: View {
    let activity: LiveActivity
    let notchSize: CGSize
    let appModel: AppModel

    var body: some View {
        switch activity {
        case .stopwatch:
            StopwatchWings(notchSize: notchSize, stopwatch: appModel.stopwatch)
        case .music:
            MusicWings(notchSize: notchSize, nowPlaying: appModel.nowPlaying)
        case .claude:
            if let session = appModel.claude.featured {
                ClaudeWings(notchSize: notchSize, session: session)
            }
        }
    }
}

/// Lays out one view on each side of the notch.
private struct Wings<Left: View, Right: View>: View {
    let notchSize: CGSize
    var wingWidth = IslandMetrics.wingWidth
    @ViewBuilder let left: Left
    @ViewBuilder let right: Right

    /// The visible part of a wing, so its content looks centered.
    private var wingContentWidth: CGFloat { wingWidth - IslandMetrics.compactTopRadius }

    var body: some View {
        HStack(spacing: 0) {
            left.frame(width: wingContentWidth)
            // The physical notch area; nothing drawn here is visible.
            Color.clear.frame(width: notchSize.width)
            right.frame(width: wingContentWidth)
        }
        .frame(height: notchSize.height)
    }
}

private struct StopwatchWings: View {
    let notchSize: CGSize
    @ObservedObject var stopwatch: Stopwatch

    var body: some View {
        Wings(notchSize: notchSize) {
            Image(systemName: stopwatch.isRunning ? "stopwatch.fill" : "pause.fill")
                .font(.system(size: 13, weight: .semibold))
        } right: {
            StopwatchTimeText(stopwatch: stopwatch, refreshInterval: 1 / 30)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
        }
        .foregroundStyle(.orange)
        .opacity(stopwatch.isRunning ? 1 : 0.5)
        .animation(.easeOut(duration: 0.2), value: stopwatch.isRunning)
    }
}

private struct ClaudeWings: View {
    let notchSize: CGSize
    let session: ClaudeSession

    var body: some View {
        Wings(notchSize: notchSize, wingWidth: IslandMetrics.claudeWingWidth) {
            HStack(spacing: 6) {
                Image(systemName: session.symbol)
                    .font(.system(size: 13, weight: .semibold))
                    .contentTransition(.symbolEffect(.replace))
                Text(session.shortName)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }
            .padding(.leading, 14)
            .padding(.trailing, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
        } right: {
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                Text(session.shortStatus)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.trailing, 14)
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .foregroundStyle(session.color)
        .animation(.easeOut(duration: 0.2), value: session.state)
    }
}

private struct MusicWings: View {
    let notchSize: CGSize
    @ObservedObject var nowPlaying: NowPlayingModel

    var body: some View {
        Wings(notchSize: notchSize) {
            ArtworkView(artwork: nowPlaying.artwork, cornerRadius: 5)
                .font(.system(size: 11))
                .frame(width: 22, height: 22)
        } right: {
            AudioBars(
                isPlaying: nowPlaying.info?.isPlaying ?? false,
                color: nowPlaying.artwork?.tint ?? .white)
        }
    }
}

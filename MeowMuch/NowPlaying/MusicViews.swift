import SwiftUI

/// The Music tab: album art on the left, track info and controls on the right.
struct MusicView: View {
    @ObservedObject var nowPlaying: NowPlayingModel
    /// Reports where the album art is, so swipes on it can skip songs.
    var onArtworkFrame: (CGRect) -> Void = { _ in }

    var body: some View {
        if let info = nowPlaying.info {
            HStack(spacing: 18) {
                ArtworkView(artwork: nowPlaying.artwork, cornerRadius: 12)
                    .frame(width: 112, height: 112)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: {
                        onArtworkFrame($0)
                    }
                    .help("Swipe to skip songs")

                VStack(alignment: .leading, spacing: 0) {
                    Text(info.title)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                    Text(info.artist.isEmpty ? info.album : info.artist)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.6))
                        .padding(.top, 2)
                    Spacer(minLength: 6)
                    ProgressBar(info: info, onSeek: nowPlaying.seek)
                    Spacer(minLength: 6)
                    controls(info)
                        .frame(maxWidth: .infinity)
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 112)
            }
            .padding(.leading, 28)
            .padding(.trailing, 32)
            .padding(.bottom, 14)
        } else {
            VStack(spacing: 6) {
                Image(systemName: "music.note")
                    .font(.system(size: 26, weight: .medium))
                Text("Nothing playing")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                Text("Play a song in YouTube Music and it will show up here.")
                    .font(.system(size: 11, design: .rounded))
                    .opacity(0.7)
            }
            .foregroundStyle(.white.opacity(0.6))
        }
    }

    private func controls(_ info: NowPlayingInfo) -> some View {
        HStack(spacing: 22) {
            ControlButton(symbol: "backward.fill", size: 16, label: "Previous",
                          action: nowPlaying.previousTrack)
                .disabled(!info.canSkipPrevious)
            ControlButton(symbol: info.isPlaying ? "pause.fill" : "play.fill", size: 22,
                          label: info.isPlaying ? "Pause" : "Play",
                          action: nowPlaying.togglePlayPause)
            ControlButton(symbol: "forward.fill", size: 16, label: "Next",
                          action: nowPlaying.nextTrack)
                .disabled(!info.canSkipNext)
        }
    }
}

private struct ControlButton: View {
    let symbol: String
    let size: CGFloat
    let label: String
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(.white)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 36, height: 30)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.3)
        .accessibilityLabel(label)
    }
}

/// Album art, or a music note when there isn't any.
struct ArtworkView: View {
    let artwork: Artwork?
    let cornerRadius: CGFloat

    var body: some View {
        // The image goes in an overlay so that non-square art (YouTube thumbnails)
        // gets cropped instead of stretching the layout.
        Color.white.opacity(0.1)
            .overlay {
                if let artwork {
                    Image(nsImage: artwork.image)
                        .resizable()
                        .scaledToFill()
                } else {
                    Image(systemName: "music.note")
                        .foregroundStyle(.white.opacity(0.5))
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

/// Progress with timestamps. Click or drag to seek.
private struct ProgressBar: View {
    let info: NowPlayingInfo
    let onSeek: (TimeInterval) -> Void

    /// Where the user is dragging to, from 0 to 1.
    @State private var dragFraction: Double?

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.25, paused: !info.isPlaying)) { _ in
            // Read the clock here: the timeline's own date stops while it's paused.
            let duration = info.duration ?? 0
            let position = dragFraction.map { $0 * duration } ?? info.position(at: Date())
            let fraction = duration > 0 ? position / duration : 0

            HStack(spacing: 8) {
                Text(Self.format(position))
                    .frame(minWidth: 32, alignment: .leading)
                bar(fraction: fraction, duration: duration)
                Text(info.duration.map(Self.format) ?? "--:--")
                    .frame(minWidth: 32, alignment: .trailing)
            }
            .font(.system(size: 10, weight: .medium, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(.white.opacity(0.6))
        }
    }

    private func bar(fraction: Double, duration: TimeInterval) -> some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.2))
                Capsule().fill(.white)
                    .frame(width: max(0, min(1, fraction)) * width)
            }
            .frame(height: dragFraction == nil ? 5 : 8)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        dragFraction = max(0, min(1, drag.location.x / width))
                    }
                    .onEnded { _ in
                        if let dragFraction { onSeek(dragFraction * duration) }
                        dragFraction = nil
                    },
                isEnabled: info.canSeek)
        }
        .frame(height: 16)
        .animation(.easeOut(duration: 0.15), value: dragFraction == nil)
    }

    /// "3:05", or "1:02:03" for long videos.
    private static func format(_ time: TimeInterval) -> String {
        let seconds = Int(time)
        if seconds >= 3600 {
            return String(format: "%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
        }
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}

/// Little bouncing bars. They're decorative: macOS doesn't share the actual sound.
struct AudioBars: View {
    let isPlaying: Bool
    let color: Color

    /// Mismatched speeds keep the bars from moving in step.
    private static let speeds: [Double] = [7.1, 9.7, 6.3, 8.6]
    private static let height: CGFloat = 14

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !isPlaying)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            HStack(spacing: 2.5) {
                ForEach(Self.speeds.indices, id: \.self) { index in
                    Capsule()
                        .fill(color)
                        .frame(width: 3, height: barHeight(index, time))
                }
            }
            .frame(height: Self.height)
        }
        .animation(.easeOut(duration: 0.25), value: isPlaying)
    }

    private func barHeight(_ index: Int, _ time: TimeInterval) -> CGFloat {
        guard isPlaying else { return 3 }
        let speed = Self.speeds[index]
        let wave = sin(time * speed + Double(index)) * 0.6 + sin(time * speed * 0.57) * 0.4
        return 3 + (Self.height - 3) * (wave + 1) / 2
    }
}

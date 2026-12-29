import Foundation

/// A snapshot of what a media player is doing.
struct NowPlayingInfo: Equatable {
    var title: String
    var artist: String
    var album: String
    /// Nil for live streams, or when the player doesn't say.
    var duration: TimeInterval?
    /// Encoded image (JPEG, PNG...). Often arrives a moment after the title.
    var artworkData: Data?
    var isPlaying: Bool
    /// 1 is normal speed.
    var rate: Double
    /// Playback position at `positionDate`. Use `position(at:)` for the live value.
    var position: TimeInterval
    var positionDate: Date
    var canSkipNext: Bool
    var canSkipPrevious: Bool
    var canSeek: Bool

    /// Players only report the position now and then, so work out the rest from the clock.
    func position(at date: Date) -> TimeInterval {
        let moved = isPlaying ? date.timeIntervalSince(positionDate) * rate : 0
        return min(max(0, position + moved), duration ?? .infinity)
    }

    func isSameTrack(as other: NowPlayingInfo) -> Bool {
        title == other.title && artist == other.artist && album == other.album
    }
}

/// A source of now-playing info that can also be controlled.
///
/// To add another source, such as Pear Desktop's local API, write a class that
/// conforms to this and pass it to `NowPlayingModel` in AppModel.swift.
@MainActor
protocol NowPlayingProvider: AnyObject {
    /// Called on every change, with nil when nothing is playing.
    var onUpdate: ((NowPlayingInfo?) -> Void)? { get set }

    func start()
    func stop()

    func togglePlayPause()
    func nextTrack()
    func previousTrack()
    func seek(to position: TimeInterval)
}

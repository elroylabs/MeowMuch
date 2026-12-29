import Foundation

/// Turns the adapter's stream of JSON lines into `NowPlayingInfo` values.
///
/// The adapter sends the full state once, then mostly "diffs" holding only the
/// fields that changed, so we keep a running copy and merge each diff into it.
struct MediaRemotePayload {
    private var fields: [String: Any] = [:]
    private var last: NowPlayingInfo?
    /// When the player measured the position we last used.
    private var lastTimestamp: Double?

    /// MediaRemote's command numbers.
    enum Command: Int {
        case togglePlayPause = 2
        case nextTrack = 4
        case previousTrack = 5
        case seek = 24
    }

    /// Applies one line of output. Returns false if the line isn't valid.
    mutating func apply(line: Data) -> Bool {
        guard let object = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
              let payload = object["payload"] as? [String: Any] else { return false }

        if object["diff"] as? Bool != true { fields.removeAll() }
        for (key, value) in payload {
            // null in a diff means the field went away.
            fields[key] = value is NSNull ? nil : value
        }
        return true
    }

    /// The current state, or nil when nothing is playing.
    mutating func info(at now: Date = Date()) -> NowPlayingInfo? {
        guard let title = fields["title"] as? String, !title.isEmpty else {
            last = nil
            lastTimestamp = nil
            return nil
        }

        let isPlaying = fields["playing"] as? Bool ?? false
        let rate = seconds("playbackRate", scale: 1) ?? 1
        let timestamp = seconds("timestampEpochMicros")
        let duration = seconds("durationMicros").flatMap { $0 > 0 ? $0 : nil }

        var info = NowPlayingInfo(
            title: title,
            artist: fields["artist"] as? String ?? "",
            album: fields["album"] as? String ?? "",
            duration: duration,
            artworkData: (fields["artworkData"] as? String).flatMap { Data(base64Encoded: $0) },
            isPlaying: isPlaying,
            // While paused the reported rate is 0. Keep 1, ready for resuming.
            rate: rate > 0 ? min(rate, 16) : 1,
            position: seconds("elapsedTimeMicros") ?? 0,
            positionDate: timestamp.map { Date(timeIntervalSince1970: $0) } ?? now,
            canSkipNext: isEnabled(.nextTrack),
            canSkipPrevious: isEnabled(.previousTrack),
            canSeek: duration != nil && isEnabled(.seek))

        // "Paused" and "playing" arrive slightly before the matching position. Until
        // it comes, carry on from our own estimate so the progress bar doesn't jump.
        if let last, last.isSameTrack(as: info), timestamp == lastTimestamp {
            info.position = last.position(at: now)
            info.positionDate = now
        }

        last = info
        lastTimestamp = timestamp
        return info
    }

    /// Web pages choose some of these numbers, so ignore impossible ones: turning a huge
    /// number into an Int would crash. The limit still leaves room for today's date.
    private func seconds(_ key: String, scale: Double = 1_000_000) -> Double? {
        guard let value = (fields[key] as? NSNumber)?.doubleValue else { return nil }
        let seconds = value / scale
        return seconds.isFinite && abs(seconds) < 100_000_000_000 ? seconds : nil
    }

    /// Players that don't list their commands get the benefit of the doubt.
    private func isEnabled(_ command: Command) -> Bool {
        guard let commands = fields["supportedCommands"] as? [[String: Any]], !commands.isEmpty else {
            return true
        }
        return commands.contains {
            $0["id"] as? Int == command.rawValue && $0["enabled"] as? Bool ?? true
        }
    }
}

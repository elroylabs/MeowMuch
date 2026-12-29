import Foundation

enum StopwatchFormat {
    /// "mm:ss.cc" under an hour, "h:mm:ss" from then on.
    static func string(_ time: TimeInterval) -> String {
        // Round down like a real stopwatch. The tiny nudge absorbs floating-point
        // error, so 1.10 doesn't show as 1.09.
        let centiseconds = Int(max(0, time) * 100 + 0.001)
        let seconds = centiseconds / 100
        if seconds >= 3600 {
            return String(format: "%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
        }
        return String(format: "%02d:%02d.%02d", seconds / 60, seconds % 60, centiseconds % 100)
    }
}

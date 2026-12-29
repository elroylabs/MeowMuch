import SwiftUI

/// The live time. Redraws on a schedule only while running.
struct StopwatchTimeText: View {
    @ObservedObject var stopwatch: Stopwatch
    /// Seconds between redraws. This affects smoothness only, never accuracy.
    var refreshInterval: Double

    var body: some View {
        TimelineView(.animation(minimumInterval: refreshInterval, paused: !stopwatch.isRunning)) { _ in
            Text(StopwatchFormat.string(stopwatch.elapsed))
                .monospacedDigit()
                .lineLimit(1)
        }
    }
}

/// The Stopwatch tab: time and buttons on the left, laps on the right.
struct StopwatchView: View {
    @ObservedObject var stopwatch: Stopwatch

    var body: some View {
        HStack(spacing: 20) {
            VStack(spacing: 14) {
                StopwatchTimeText(stopwatch: stopwatch, refreshInterval: 1 / 60)
                    .font(.system(size: 40, weight: .medium, design: .rounded))
                    .foregroundStyle(.white)
                HStack(spacing: 10) {
                    secondaryButton
                    StopwatchButton(
                        title: primaryTitle,
                        color: stopwatch.isRunning ? .red : .green,
                        action: stopwatch.toggle)
                }
            }
            .frame(width: 210)

            LapList(laps: stopwatch.laps)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.horizontal, 28)
        .padding(.top, 8)
        .padding(.bottom, 16)
    }

    private var primaryTitle: String {
        if stopwatch.isRunning { return "Pause" }
        return stopwatch.hasStarted ? "Resume" : "Start"
    }

    /// Lap while running, Reset while paused, like the iPhone's Clock app.
    @ViewBuilder
    private var secondaryButton: some View {
        if stopwatch.hasStarted && !stopwatch.isRunning {
            StopwatchButton(title: "Reset", color: .white, action: stopwatch.reset)
        } else {
            StopwatchButton(title: "Lap", color: .white, action: stopwatch.lap)
                .disabled(!stopwatch.isRunning)
        }
    }
}

private struct StopwatchButton: View {
    let title: String
    let color: Color
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(color)
                .frame(width: 88, height: 32)
                .background(Capsule().fill(color.opacity(0.2)))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.4)
    }
}

/// Scrollable laps, newest first.
private struct LapList: View {
    let laps: [Stopwatch.Lap]

    var body: some View {
        if laps.isEmpty {
            Text("No laps yet")
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.4))
        } else {
            VStack(spacing: 4) {
                row("Lap", "Time", "Total")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.45))
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(laps.reversed()) { lap in
                            row("\(lap.id)",
                                StopwatchFormat.string(lap.time),
                                StopwatchFormat.string(lap.total))
                        }
                    }
                }
                .scrollIndicators(.never)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
            }
        }
    }

    private func row(_ number: String, _ time: String, _ total: String) -> some View {
        HStack(spacing: 0) {
            Text(number).frame(width: 34, alignment: .leading)
            Text(time).frame(maxWidth: .infinity, alignment: .trailing)
            Text(total).frame(maxWidth: .infinity, alignment: .trailing)
                .opacity(0.6)
        }
    }
}

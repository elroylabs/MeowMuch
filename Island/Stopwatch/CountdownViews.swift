import SwiftUI

/// The time left. Redraws on a schedule only while running.
struct CountdownText: View {
    @ObservedObject var countdown: Countdown

    var body: some View {
        // Several looks a second, so the number changes close to the right moment.
        TimelineView(.animation(minimumInterval: 0.2, paused: !countdown.isRunning)) { _ in
            Text(Countdown.format(countdown.remaining))
                .monospacedDigit()
                .lineLimit(1)
        }
    }
}

/// The stopwatch tab: a switch at the top, then the stopwatch or the timer.
struct ClockView: View {
    @ObservedObject var model: IslandViewModel

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 2) {
                modeButton("Stopwatch", showsTimer: false)
                modeButton("Timer", showsTimer: true)
            }
            .padding(2)
            .background(Capsule().fill(.white.opacity(0.1)))
            .padding(.top, 4)

            if model.showsTimer {
                CountdownView(countdown: model.appModel.countdown)
            } else {
                StopwatchView(stopwatch: model.appModel.stopwatch)
            }
        }
    }

    private func modeButton(_ title: String, showsTimer: Bool) -> some View {
        let isSelected = model.showsTimer == showsTimer
        return Button { model.showsTimer = showsTimer } label: {
            Text(title)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(isSelected ? 1 : 0.55))
                .frame(width: 82, height: 20)
                .background(Capsule().fill(.white.opacity(isSelected ? 0.2 : 0)))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Time and buttons on the left, quick lengths on the right.
private struct CountdownView: View {
    @ObservedObject var countdown: Countdown

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)

    var body: some View {
        HStack(spacing: 20) {
            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    adjustButton("minus", label: "One minute less", minutes: -1)
                    Group {
                        if countdown.state == .finished {
                            Text("Time's up").foregroundStyle(.orange)
                        } else {
                            CountdownText(countdown: countdown).foregroundStyle(.white)
                        }
                    }
                    .font(.system(size: 36, weight: .medium, design: .rounded))
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity)
                    adjustButton("plus", label: "One minute more", minutes: 1)
                }
                HStack(spacing: 10) {
                    StopwatchButton(
                        title: countdown.state == .finished ? "Done" : "Cancel", color: .white,
                        action: countdown.reset)
                        .disabled(countdown.state == .ready)
                    StopwatchButton(
                        title: primaryTitle, color: countdown.isRunning ? .red : .green,
                        action: countdown.toggle)
                }
            }
            .frame(width: 220)

            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(Countdown.presets, id: \.self) { minutes in
                    Button { countdown.start(minutes: minutes) } label: {
                        VStack(spacing: 0) {
                            Text("\(minutes)").font(.system(size: 15, weight: .semibold, design: .rounded))
                            Text("min").font(.system(size: 9, weight: .medium, design: .rounded)).opacity(0.6)
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(RoundedRectangle(cornerRadius: 10).fill(.white.opacity(0.1)))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Start a \(minutes)-minute timer")
                }
            }
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 10)
        .frame(maxHeight: .infinity)
    }

    private var primaryTitle: String {
        switch countdown.state {
        case .ready: "Start"
        case .running: "Pause"
        case .paused: "Resume"
        case .finished: "Restart"
        }
    }

    private func adjustButton(_ symbol: String, label: String, minutes: Int) -> some View {
        Button { countdown.adjust(minutes: minutes) } label: {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 26, height: 26)
                .background(Circle().fill(.white.opacity(0.12)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        // Hold it down to keep going.
        .buttonRepeatBehavior(.enabled)
        .help(label)
        .accessibilityLabel(label)
    }
}

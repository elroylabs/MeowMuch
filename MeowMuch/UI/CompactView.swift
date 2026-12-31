import SwiftUI

/// The compact "live activity": a wing on each side of the notch.
struct CompactView: View {
    let activity: LiveActivity
    let notchSize: CGSize
    /// Observed, so the wings update when an AI task changes state.
    @ObservedObject var appModel: AppModel

    /// Nil when the cat is turned off.
    private var pet: PetMood? { appModel.showsPet ? appModel.petMood : nil }

    var body: some View {
        switch activity {
        case .stopwatch:
            StopwatchWings(notchSize: notchSize, stopwatch: appModel.stopwatch, pet: pet)
        case .timer:
            CountdownWings(notchSize: notchSize, countdown: appModel.countdown, pet: pet)
        case .music:
            MusicWings(notchSize: notchSize, nowPlaying: appModel.nowPlaying, pet: pet)
        case .clockAndMusic:
            ClockAndMusicWings(notchSize: notchSize, appModel: appModel, pet: pet)
        case .calendar:
            if let event = appModel.calendar.startingSoon {
                CalendarWings(notchSize: notchSize, event: event, pet: pet)
            }
        case .charger:
            ChargerWings(notchSize: notchSize, battery: appModel.battery, pet: pet)
        case .assistant:
            if let session = appModel.assistant.featured {
                AssistantWings(notchSize: notchSize, session: session, pet: pet)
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
    let pet: PetMood?

    var body: some View {
        Wings(notchSize: notchSize) {
            HStack(spacing: 5) {
                Image(systemName: stopwatch.isRunning ? "stopwatch.fill" : "pause.fill")
                    .font(.system(size: 13, weight: .semibold))
                if let pet { PetView(mood: pet) }
            }
        } right: {
            StopwatchTimeText(stopwatch: stopwatch, refreshInterval: 1 / 30)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
        }
        .foregroundStyle(.orange)
        .opacity(stopwatch.isRunning ? 1 : 0.5)
        .animation(.easeOut(duration: 0.2), value: stopwatch.isRunning)
    }
}

private struct CountdownWings: View {
    let notchSize: CGSize
    @ObservedObject var countdown: Countdown
    let pet: PetMood?

    var body: some View {
        let isPaused = countdown.isActive && !countdown.isRunning
        Wings(notchSize: notchSize) {
            HStack(spacing: 5) {
                Image(systemName: isPaused ? "pause.fill" : "timer")
                    .font(.system(size: 13, weight: .semibold))
                if let pet { PetView(mood: pet) }
            }
        } right: {
            Group {
                if countdown.state == .finished {
                    Text("Time's up")
                } else {
                    CountdownText(countdown: countdown)
                }
            }
            .font(.system(size: 12, weight: .semibold, design: .rounded))
        }
        .foregroundStyle(.orange)
        .opacity(isPaused ? 0.5 : 1)
        .animation(.easeOut(duration: 0.2), value: isPaused)
    }
}

/// The running stopwatch or timer on the left and music on the right. The cat sits with
/// whichever started last.
private struct ClockAndMusicWings: View {
    let notchSize: CGSize
    @ObservedObject var appModel: AppModel
    let pet: PetMood?

    var body: some View {
        let nowPlaying = appModel.nowPlaying
        let isMusicLatest = appModel.latestStarted == .music
        Wings(notchSize: notchSize, wingWidth: IslandMetrics.sharedWingWidth) {
            HStack(spacing: 5) {
                Image(systemName: appModel.runningClock == .timer ? "timer" : "stopwatch.fill")
                    .font(.system(size: 13, weight: .semibold))
                Group {
                    if appModel.runningClock == .timer {
                        CountdownText(countdown: appModel.countdown)
                    } else {
                        StopwatchTimeText(stopwatch: appModel.stopwatch, refreshInterval: 1 / 30)
                    }
                }
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .minimumScaleFactor(0.8)
                if let pet, !isMusicLatest { PetView(mood: pet) }
            }
            .foregroundStyle(.orange)
        } right: {
            HStack(spacing: 7) {
                if let pet, isMusicLatest { PetView(mood: pet) }
                AudioBars(
                    isPlaying: nowPlaying.info?.isPlaying ?? false,
                    color: nowPlaying.artwork?.tint ?? .white)
                ArtworkView(artwork: nowPlaying.artwork, cornerRadius: 5)
                    .font(.system(size: 11))
                    .frame(width: 22, height: 22)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: isMusicLatest)
    }
}

private struct AssistantWings: View {
    let notchSize: CGSize
    let session: AssistantSession
    let pet: PetMood?

    var body: some View {
        Wings(notchSize: notchSize, wingWidth: IslandMetrics.namedWingWidth) {
            HStack(spacing: 6) {
                Image(systemName: session.symbol)
                    .font(.system(size: 13, weight: .semibold))
                    .contentTransition(.symbolEffect(.replace))
                TimelineView(.periodic(from: session.stateSince, by: 1)) { context in
                    // No cat, no cat talk: show the task's name instead.
                    let text = pet == nil ? session.shortName : session.catPhrase(at: context.date)
                    Text(text)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        // Shrink a phrase a little if needed, but let long names trail off.
                        .minimumScaleFactor(pet == nil ? 1 : 0.8)
                        .contentTransition(.opacity)
                        .animation(.easeInOut(duration: 0.3), value: text)
                }
            }
            .padding(.leading, 14)
            .padding(.trailing, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
        } right: {
            HStack(spacing: 0) {
                if let pet { PetView(mood: pet, roam: pet == .pacing ? 40 : 0) }
                Spacer(minLength: 6)
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    Text(session.shortStatus)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .padding(.leading, 6)
            .padding(.trailing, 14)
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .foregroundStyle(session.color)
        .animation(.easeOut(duration: 0.2), value: session.state)
    }
}

private struct CalendarWings: View {
    let notchSize: CGSize
    let event: CalendarEvent
    let pet: PetMood?

    var body: some View {
        Wings(notchSize: notchSize, wingWidth: IslandMetrics.namedWingWidth) {
            HStack(spacing: 6) {
                Image(systemName: event.joinURL == nil ? "calendar" : "video.fill")
                    .foregroundStyle(.green)
                Text(event.title)
                    .lineLimit(1)
            }
            .padding(.leading, 14)
            .padding(.trailing, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
        } right: {
            HStack(spacing: 0) {
                if let pet { PetView(mood: pet) }
                Spacer(minLength: 6)
                TimelineView(.periodic(from: .now, by: 5)) { context in
                    Text(event.countdown(at: context.date))
                        .foregroundStyle(.green)
                        .monospacedDigit()
                        .lineLimit(1)
                }
            }
            .padding(.leading, 6)
            .padding(.trailing, 14)
        }
        .font(.system(size: 12, weight: .semibold, design: .rounded))
        .foregroundStyle(.white)
    }
}

/// Shown for a moment when the charger is plugged in or out.
private struct ChargerWings: View {
    let notchSize: CGSize
    @ObservedObject var battery: BatteryMonitor
    let pet: PetMood?

    var body: some View {
        let isPluggedIn = battery.reading?.isPluggedIn == true
        Wings(notchSize: notchSize, wingWidth: IslandMetrics.namedWingWidth) {
            HStack(spacing: 6) {
                Image(systemName: isPluggedIn ? "bolt.fill" : "bolt.slash.fill")
                Text(isPluggedIn ? "Plugged in" : "Unplugged")
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }
            .padding(.leading, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
        } right: {
            HStack(spacing: 0) {
                if let pet { PetView(mood: pet) }
                Spacer(minLength: 6)
                if let level = battery.reading?.level {
                    Text("\(level)%").monospacedDigit()
                }
            }
            .padding(.leading, 6)
            .padding(.trailing, 14)
        }
        .font(.system(size: 12, weight: .semibold, design: .rounded))
        .foregroundStyle(isPluggedIn ? .green : .yellow)
    }
}

private struct MusicWings: View {
    let notchSize: CGSize
    @ObservedObject var nowPlaying: NowPlayingModel
    let pet: PetMood?

    var body: some View {
        Wings(notchSize: notchSize) {
            ArtworkView(artwork: nowPlaying.artwork, cornerRadius: 5)
                .font(.system(size: 11))
                .frame(width: 22, height: 22)
        } right: {
            HStack(spacing: 6) {
                if let pet { PetView(mood: pet) }
                AudioBars(
                    isPlaying: nowPlaying.info?.isPlaying ?? false,
                    color: nowPlaying.artwork?.tint ?? .white)
            }
        }
    }
}

import Foundation

/// What the cat is up to, and how it moves while doing it.
enum PetMood: Equatable, CaseIterable {
    case sleeping, sitting, running, dancing, pacing, waving, celebrating, sad, happy, zapped

    /// Seconds between redraws. Calm moods redraw less often, to save power.
    var frameDuration: TimeInterval {
        switch self {
        case .sleeping: 0.5
        case .sad: 0.25
        case .sitting: 0.1
        case .running, .dancing, .pacing, .waving, .celebrating, .happy, .zapped: 1 / 24
        }
    }

    func pose(at date: Date) -> PetPose {
        let time = date.timeIntervalSinceReferenceDate
        /// Swings between -1 and 1, once every `seconds`.
        func wave(_ seconds: Double) -> Double { sin(time / seconds * 2 * .pi) }

        switch self {
        case .sleeping:
            return PetPose(stance: .curledUp, eyes: .closed, breath: (wave(4) + 1) / 2)
        case .sitting:
            // A quick blink now and then.
            let isBlinking = time.truncatingRemainder(dividingBy: 4.7) < 0.2
            return PetPose(eyes: isBlinking ? .closed : .open, tail: wave(2.8))
        case .running:
            return PetPose(
                stance: .walking, lift: 1.5 * abs(wave(0.44)), tail: wave(0.44),
                stride: time / 0.44 * 2 * .pi)
        case .dancing:
            let sway = wave(1)
            return PetPose(
                eyes: .smiling, lift: 1.5 * abs(sway), tail: sway,
                leftPaw: (1 + sway) / 2, rightPaw: (1 - sway) / 2, lean: 6 * sway)
        case .pacing:
            // There and back in eight seconds.
            let lap = time.truncatingRemainder(dividingBy: 8) / 4
            let goesBack = lap >= 1
            return PetPose(
                stance: .walking, tail: wave(1.6), stride: time / 0.8 * 2 * .pi,
                facesLeft: goesBack, position: goesBack ? 2 - lap : lap)
        case .waving:
            return PetPose(tail: wave(1.6), leftPaw: 0.8 + 0.2 * wave(0.5))
        case .celebrating:
            return PetPose(
                eyes: .smiling, lift: 6 * abs(wave(0.9)), tail: wave(0.45), leftPaw: 1, rightPaw: 1)
        case .sad:
            return PetPose(eyes: .worried, tail: 0.4 * wave(4))
        case .happy:
            return PetPose(eyes: .smiling, lift: 1.5 * abs(wave(0.6)), tail: wave(0.6))
        case .zapped:
            // Trembling, while a spark jumps from side to side.
            return PetPose(
                eyes: .shocked, tail: wave(0.17), leftPaw: 0.5, rightPaw: 0.5, lean: 3 * wave(0.13),
                spark: time.truncatingRemainder(dividingBy: 0.8) < 0.4 ? .left : .right)
        }
    }
}

extension AppModel {
    /// The cat reacts to whatever is showing beside the notch.
    var petMood: PetMood { liveActivity.map(petMood) ?? .sleeping }

    private func petMood(for activity: LiveActivity) -> PetMood {
        switch activity {
        case .clockAndMusic: petMood(for: latestStarted == .music ? .music : runningClock)
        case .assistant:
            switch assistant.featured?.state {
            case .needsInput: .waving
            case .finished: .celebrating
            case .failed: .sad
            case .working, nil: .pacing
            }
        case .music: nowPlaying.info?.isPlaying == true ? .dancing : .sitting
        case .calendar: .waving
        case .charger: .zapped
        case .timer:
            if countdown.state == .finished { .celebrating } else { countdown.isRunning ? .running : .sitting }
        case .stopwatch: stopwatch.isRunning ? .running : .sitting
        }
    }
}

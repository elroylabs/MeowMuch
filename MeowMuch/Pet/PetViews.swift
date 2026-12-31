import SwiftUI

/// The cat, acting out its mood.
struct PetView: View {
    let mood: PetMood
    /// Extra width the cat can walk around in.
    var roam: CGFloat = 0

    /// Points per drawing unit.
    private static let scale: CGFloat = 0.55
    /// Room above the cat for jumping.
    private static let headroom: CGFloat = 4

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.catBreed) private var breed

    var body: some View {
        // Movement follows the clock, so a redraw in between doesn't restart it.
        TimelineView(.periodic(from: .now, by: reduceMotion ? 3600 : mood.frameDuration)) { context in
            let date = reduceMotion ? Date(timeIntervalSinceReferenceDate: 1) : context.date
            let pose = mood.pose(at: date)
            Canvas { graphics, _ in
                var graphics = graphics
                graphics.translateBy(x: roam * pose.position, y: Self.headroom)
                graphics.scaleBy(x: Self.scale, y: Self.scale)
                PetDrawing(pose: pose, breed: breed).draw(in: graphics)
            }
        }
        .frame(
            width: PetDrawing.canvas.width * Self.scale + roam,
            height: PetDrawing.canvas.height * Self.scale + Self.headroom)
        .accessibilityHidden(true)
    }
}

/// Nothing going on: the cat naps on one side of the notch and snores on the other.
struct SleepingPetWings: View {
    let notchSize: CGSize

    var body: some View {
        HStack(spacing: 0) {
            PetView(mood: .sleeping).frame(width: IslandMetrics.petWingWidth)
            Color.clear.frame(width: notchSize.width)
            Snore().frame(width: IslandMetrics.petWingWidth)
        }
        .frame(height: notchSize.height)
    }
}

/// z, zz, zzz, then a pause. No fading: this can run all day, and fades cost power.
private struct Snore: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.periodic(from: Date(timeIntervalSinceReferenceDate: 0), by: 1.2)) { context in
            let step = Int(context.date.timeIntervalSinceReferenceDate / 1.2 + 0.01) % 4
            HStack(alignment: .bottom, spacing: 1) {
                ForEach(0..<3, id: \.self) { index in
                    Text("z")
                        .font(.system(size: 8 + CGFloat(index) * 2, weight: .bold, design: .rounded))
                        .offset(y: CGFloat(index) * -3)
                        .opacity(reduceMotion || index < step ? 0.55 : 0)
                }
            }
            .foregroundStyle(.white)
        }
        .accessibilityHidden(true)
    }
}

/// The cat in the open island. Click it to pet it.
struct PetButton: View {
    @ObservedObject var appModel: AppModel
    @State private var pets = 0
    @State private var isHappy = false

    /// It wakes up when you open the island.
    private var mood: PetMood {
        if isHappy { return .happy }
        return appModel.petMood == .sleeping ? .sitting : appModel.petMood
    }

    var body: some View {
        Button { pets += 1 } label: {
            PetView(mood: mood)
                .overlay(alignment: .topTrailing) {
                    if isHappy {
                        Image(systemName: "heart.fill")
                            .font(.system(size: 8))
                            .foregroundStyle(.pink)
                            .offset(x: 5)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Pet the cat")
        .accessibilityLabel("Pet the cat")
        // Each click starts this over, so petting keeps it happy.
        .task(id: pets) {
            guard pets > 0 else { return }
            withAnimation(IslandMetrics.spring) { isHappy = true }
            try? await Task.sleep(for: .seconds(1.8))
            guard !Task.isCancelled else { return }
            withAnimation(IslandMetrics.spring) { isHappy = false }
        }
    }
}

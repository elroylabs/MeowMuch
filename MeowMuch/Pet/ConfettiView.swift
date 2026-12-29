import SwiftUI

/// A short burst of confetti falling out from under the island.
struct ConfettiView: View {
    static let duration: TimeInterval = 2.2

    let start: Date
    /// Where the pieces come from.
    let islandSize: CGSize

    private struct Piece {
        let x = CGFloat.random(in: -0.5...0.5)
        let speedX = CGFloat.random(in: -90...90)
        let speedY = CGFloat.random(in: -10...70)
        let spin = Double.random(in: -9...9)
        let delay = Double.random(in: 0...0.35)
        let color = [Color.pink, .orange, .yellow, .green, .cyan, .purple].randomElement()!
    }
    @State private var pieces = (0..<60).map { _ in Piece() }

    var body: some View {
        TimelineView(.animation) { context in
            Canvas { graphics, size in
                for piece in pieces {
                    let time = context.date.timeIntervalSince(start) - piece.delay
                    let life = time / (Self.duration - piece.delay)
                    guard time > 0, life < 1 else { continue }

                    var layer = graphics
                    layer.opacity = min(1, (1 - life) * 2.5)
                    layer.translateBy(
                        x: size.width / 2 + piece.x * islandSize.width * 0.9 + piece.speedX * time,
                        y: islandSize.height - 6 + piece.speedY * time + 45 * time * time)
                    layer.rotate(by: .radians(piece.spin * time))
                    // Squashing one side makes it look like it's tumbling.
                    let height = 6 * abs(cos(piece.spin * time)) + 1
                    layer.fill(
                        Path(CGRect(x: -2, y: -height / 2, width: 4, height: height)),
                        with: .color(piece.color))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

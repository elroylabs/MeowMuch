import SwiftUI

/// How the cat is holding itself at one moment.
struct PetPose: Equatable {
    enum Stance { case curledUp, sitting, walking }
    enum Eyes { case open, closed, smiling, worried, shocked }
    enum Spark { case left, right }

    var stance = Stance.sitting
    var eyes = Eyes.open
    /// How far off the ground, in drawing units.
    var lift = 0.0
    /// 0 is breathed out, 1 is breathed in.
    var breath = 0.0
    /// The tail's swing, from -1 to 1.
    var tail = 0.0
    /// How far each front paw is raised, from 0 to 1.
    var leftPaw = 0.0
    var rightPaw = 0.0
    /// Sideways tilt while sitting, in degrees.
    var lean = 0.0
    /// Where the legs are in their stride, in radians.
    var stride = 0.0
    var facesLeft = false
    /// Where the cat is along the space it can roam, from 0 to 1.
    var position = 0.0
    /// An electric shock: the fur stands on end, with a bolt on this side.
    var spark: Spark?
}

/// Draws the cat on a 48 x 40 canvas, standing on the bottom edge.
struct PetDrawing {
    static let canvas = CGSize(width: 48, height: 40)

    private static let pink = Color(red: 0.98, green: 0.52, blue: 0.55)
    private static let electric = Color(red: 1, green: 0.85, blue: 0.25)
    private static let ink = GraphicsContext.Shading.color(Color(red: 0.17, green: 0.10, blue: 0.08))

    let pose: PetPose
    private let coat: CatCoat
    private let fur: GraphicsContext.Shading
    private let light: GraphicsContext.Shading
    private let paws: GraphicsContext.Shading
    private let tail: GraphicsContext.Shading

    init(pose: PetPose, breed: CatBreed = .orangeTabby) {
        self.pose = pose
        coat = breed.coat
        fur = .linearGradient(coat.fur, startPoint: .zero, endPoint: CGPoint(x: 0, y: 40))
        light = .color(coat.light)
        paws = .color(coat.points ?? coat.light)
        tail = (coat.points ?? coat.patches?.second).map { .color($0) } ?? fur
    }

    func draw(in graphics: GraphicsContext) {
        var graphics = graphics
        if pose.facesLeft {
            graphics.translateBy(x: Self.canvas.width, y: 0)
            graphics.scaleBy(x: -1, y: 1)
        }
        graphics.translateBy(x: 0, y: -pose.lift)

        switch pose.stance {
        case .curledUp: drawCurledUp(graphics)
        case .sitting: drawSitting(graphics)
        case .walking: drawWalking(graphics)
        }
    }

    // MARK: - Stances

    private func drawCurledUp(_ g: GraphicsContext) {
        let rise = 2.2 * pose.breath
        let body = CGRect(x: 3, y: 14 - rise, width: 33, height: 24 + rise)
        g.fill(Path(ellipseIn: body), with: fur)
        patches(g, on: Path(ellipseIn: body), first: (4, 12, 15, 15), second: (18, 11, 13, 12))
        stripes(g, at: [12, 18, 24], top: 16.6 - rise)
        // The tail wraps around the front.
        curve(g, from: (6, 32), via: (12, 39), to: (24, 36.5), width: 4.6, tail)
        curve(g, from: (21, 36.9), via: (22, 36.9), to: (24, 36.5), width: 4.4, paws)
        drawHead(g, x: 35, y: 28 - rise * 0.3, scale: 0.9)
    }

    private func drawSitting(_ g: GraphicsContext) {
        if let spark = pose.spark { drawBolt(g, side: spark == .left ? -1 : 1) }
        var g = g
        g.translateBy(x: 24, y: 40)
        g.rotate(by: .degrees(pose.lean))
        g.translateBy(x: -24, y: -40)

        curve(g, from: (30, 35), via: (43, 37), to: (41 + 2.5 * pose.tail, 25), width: 4.2, tail)
        drawRaisedPaw(g, side: -1, amount: pose.leftPaw)
        drawRaisedPaw(g, side: 1, amount: pose.rightPaw)
        if pose.spark != nil { spikes(g, around: CGRect(x: 14, y: 18, width: 20, height: 21), fur) }
        ellipse(g, 14, 18, 20, 21, fur)
        patches(
            g, on: Path(ellipseIn: CGRect(x: 14, y: 18, width: 20, height: 21)),
            first: (27, 22, 10, 12), second: (10, 24, 9, 10))
        ellipse(g, 18.5, 22, 11, 14, light)
        ellipse(g, 14.5, 34.5, 8.5, 4.8, paws)
        ellipse(g, 25, 34.5, 8.5, 4.8, paws)
        // A worried cat hangs its head.
        drawHead(g, x: 24, y: pose.eyes == .worried ? 15.5 : 13, scale: 1)
    }

    private func drawRaisedPaw(_ g: GraphicsContext, side: Double, amount: Double) {
        guard amount > 0.05 else { return }
        let paw = (x: 24 + side * (11 + 6 * amount), y: 29 - 14 * amount)
        curve(g, from: (24 + side * 7, 26), via: (24 + side * 16, 26), to: paw, width: 4.6, fur)
        ellipse(g, paw.x - 2.5, paw.y - 2.8, 5, 5, paws)
    }

    private func drawWalking(_ g: GraphicsContext) {
        let bob = 0.6 * abs(sin(pose.stride))
        curve(g, from: (9, 20), via: (1, 17), to: (4 + 2 * pose.tail, 6), width: 3.8, tail)

        // Opposite legs move together.
        for (hip, phase) in [(12.0, 0.0), (17, .pi), (27, .pi), (32, 0)] {
            let swing = pose.stride + phase
            let foot = (x: hip + 4 * sin(swing), y: 37 - 2.5 * max(0, cos(swing)))
            curve(g, from: (hip, 27), via: (hip + sin(swing), 32), to: foot, width: 4.4, fur)
            ellipse(g, foot.x - 2.2, foot.y - 2.2, 4.4, 4.4, paws)
        }

        var body = g
        body.translateBy(x: 0, y: -bob)
        let torso = Path(roundedRect: CGRect(x: 7, y: 15.5, width: 29, height: 14.5), cornerRadius: 7)
        body.fill(torso, with: fur)
        patches(body, on: torso, first: (5, 13, 12, 11), second: (17, 13, 10, 9))
        stripes(body, at: [12.5, 17.5, 22.5], top: 16.4)
        drawHead(body, x: 35.5, y: 14.5, scale: 0.88)
    }

    // MARK: - Head

    private func drawHead(_ g: GraphicsContext, x: Double, y: Double, scale: Double) {
        // From here on, (0, 0) is the middle of the face.
        var g = g
        g.translateBy(x: x, y: y)
        g.scaleBy(x: scale, y: scale)
        // The fur's shading runs down the whole cat, so line it up again.
        let fur = GraphicsContext.Shading.linearGradient(
            coat.fur,
            startPoint: CGPoint(x: 0, y: -12), endPoint: CGPoint(x: 0, y: 9))

        if !coat.hasFoldedEars { drawEars(g, fur) }
        let face = CGRect(x: -12, y: -9, width: 24, height: 18)
        if pose.spark != nil { spikes(g, around: face, fur) }
        g.fill(Path(ellipseIn: face), with: fur)
        patches(g, on: Path(ellipseIn: face), first: (-15, -13, 13, 13), second: (4, -13, 11, 9))
        if let points = coat.points {
            // Darkest in the middle of the face, fading into the fur.
            g.fill(
                Path(ellipseIn: CGRect(x: -9, y: -6, width: 18, height: 14.5)),
                with: .radialGradient(
                    Gradient(stops: [
                        .init(color: points, location: 0.7), .init(color: points.opacity(0), location: 1),
                    ]),
                    center: CGPoint(x: 0, y: 1.2), startRadius: 0, endRadius: 9))
        }
        if let stripes = coat.stripes {
            for (offset, end) in [(-3.0, -5.4), (0, -4.4), (3, -5.4)] {
                curve(g, from: (offset, -7.8), via: (offset, -6.5), to: (offset * 0.8, end),
                      width: 1.4, .color(stripes))
            }
        }
        // Folded ears lie on top of the head.
        if coat.hasFoldedEars { drawEars(g, fur) }
        let muzzle = coat.points.map { GraphicsContext.Shading.color($0) } ?? light
        ellipse(g, -5, 1, 5.6, 5, muzzle)
        ellipse(g, -0.6, 1, 5.6, 5, muzzle)
        for side in [-1.0, 1] { drawEye(g, side: side) }

        let nose = polygon([(-1.3, 1.6), (1.3, 1.6), (0, 3)])
        g.fill(nose, with: .color(Self.pink))
        g.stroke(nose, with: .color(Self.pink), style: StrokeStyle(lineWidth: 0.8, lineJoin: .round))
        if pose.eyes == .shocked { ellipse(g, -1.5, 3.8, 3, 3.6, Self.ink) }
    }

    private func drawEars(_ g: GraphicsContext, _ fur: GraphicsContext.Shading) {
        for side in [-1.0, 1] {
            let marking = coat.points ?? (side < 0 ? coat.patches?.first : coat.patches?.second)
            let shading = marking.map { GraphicsContext.Shading.color($0) } ?? fur
            if coat.hasFoldedEars { drawFoldedEar(g, side: side) } else { drawEar(g, side: side, shading) }
        }
    }

    /// The tip hangs forward over the head, so only the back of the ear shows.
    private func drawFoldedEar(_ g: GraphicsContext, side: Double) {
        let drop = pose.eyes == .worried ? 1.5 : 0
        let ear = polygon([(side * 3.6, -8.6), (side * 9.6, -6.2 + drop), (side * 9.4, -3.6 + drop)])
        let shading = GraphicsContext.Shading.color(coat.stripes ?? coat.light)
        g.fill(ear, with: shading)
        g.stroke(ear, with: shading, style: StrokeStyle(lineWidth: 2.2, lineJoin: .round))
    }

    private func drawEar(_ g: GraphicsContext, side: Double, _ fur: GraphicsContext.Shading) {
        let points: [(Double, Double)] = pose.eyes == .worried
            ? [(side * 11, 1), (side * 16, -3), (side * 6, -7)]
            : [(side * 10, -3), (side * 9.5, -12), (side * 3, -7.5)]
        let ear = polygon(points)
        g.fill(ear, with: fur)
        g.stroke(ear, with: fur, style: StrokeStyle(lineWidth: 2.4, lineJoin: .round))

        // The pink inside is the same shape, shrunk toward its middle.
        let middle = (x: points.map(\.0).reduce(0, +) / 3, y: points.map(\.1).reduce(0, +) / 3)
        let inside = points.map {
            (middle.x + ($0.0 - middle.x) * 0.55, middle.y + ($0.1 - middle.y) * 0.55)
        }
        g.fill(polygon(inside), with: .color(Self.pink.opacity(0.8)))
    }

    private func drawEye(_ g: GraphicsContext, side: Double) {
        let x = side * 5.4, y = -0.6
        switch pose.eyes {
        case .open, .worried:
            if let color = coat.eyes {
                ellipse(g, x - 2.2, y - 2.3, 4.4, 4.6, .color(color))
                ellipse(g, x - 1.2, y - 1.8, 2.4, 3.6, Self.ink)
            } else {
                ellipse(g, x - 1.6, y - 2.1, 3.2, 4.2, Self.ink)
            }
            ellipse(g, x - 0.3, y - 1.5, 1.3, 1.3, .color(.white))
            if pose.eyes == .worried {
                // Eyebrows, higher in the middle.
                curve(g, from: (x - side * 2, y - 4.6), via: (x, y - 4.2), to: (x + side * 2.2, y - 2.9),
                      width: 1.2, .color(coat.eyeLines))
            }
        case .shocked:
            // Wide open, with tiny pupils.
            ellipse(g, x - 3.2, y - 3.6, 6.4, 6.8, Self.ink)
            ellipse(g, x - 2.7, y - 3.1, 5.4, 5.8, .color(.white))
            ellipse(g, x - 0.9, y - 1.1, 1.8, 1.8, Self.ink)
        case .closed:
            curve(g, from: (x - 2.2, y), via: (x, y + 2.4), to: (x + 2.2, y), width: 1.3, .color(coat.eyeLines))
        case .smiling:
            curve(g, from: (x - 2.2, y + 1), via: (x, y - 2.4), to: (x + 2.2, y + 1), width: 1.3, .color(coat.eyeLines))
        }
    }

    // MARK: - Shapes

    /// Fur standing on end around an oval.
    private func spikes(_ g: GraphicsContext, around oval: CGRect, _ shading: GraphicsContext.Shading) {
        let count = 16
        g.fill(polygon((0..<count * 2).map { index in
            let angle = Double(index) / Double(count) * .pi
            let reach = index.isMultiple(of: 2) ? 1.0 : 1.32
            return (oval.midX + cos(angle) * oval.width / 2 * reach, oval.midY + sin(angle) * oval.height / 2 * reach)
        }), with: shading)
    }

    private func drawBolt(_ g: GraphicsContext, side: Double) {
        let points = [(1.5, -7.0), (-3.5, 1), (-0.5, 1), (-1.5, 7), (3.5, -1.5), (0.5, -1.5)]
        g.fill(polygon(points.map { (24 + side * (20 + $0.0), 9 + $0.1) }), with: .color(Self.electric))
    }

    private func stripes(_ g: GraphicsContext, at positions: [Double], top: Double) {
        guard let color = coat.stripes else { return }
        for x in positions {
            curve(g, from: (x, top), via: (x + 0.8, top + 2.7), to: (x, top + 5.4),
                  width: 1.8, .color(color))
        }
    }

    /// Two big spots, kept inside the shape they're on.
    private func patches(
        _ g: GraphicsContext, on shape: Path, first: (Double, Double, Double, Double),
        second: (Double, Double, Double, Double)
    ) {
        guard let patches = coat.patches else { return }
        var g = g
        g.clip(to: shape)
        ellipse(g, first.0, first.1, first.2, first.3, .color(patches.first))
        ellipse(g, second.0, second.1, second.2, second.3, .color(patches.second))
    }

    private func ellipse(
        _ g: GraphicsContext, _ x: Double, _ y: Double, _ width: Double, _ height: Double,
        _ shading: GraphicsContext.Shading
    ) {
        g.fill(Path(ellipseIn: CGRect(x: x, y: y, width: width, height: height)), with: shading)
    }

    private func curve(
        _ g: GraphicsContext, from start: (Double, Double), via control: (Double, Double),
        to end: (Double, Double), width: Double, _ shading: GraphicsContext.Shading
    ) {
        var path = Path()
        path.move(to: CGPoint(x: start.0, y: start.1))
        path.addQuadCurve(
            to: CGPoint(x: end.0, y: end.1), control: CGPoint(x: control.0, y: control.1))
        g.stroke(path, with: shading, style: StrokeStyle(lineWidth: width, lineCap: .round))
    }

    private func polygon(_ points: [(Double, Double)]) -> Path {
        var path = Path()
        path.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
        path.closeSubpath()
        return path
    }
}

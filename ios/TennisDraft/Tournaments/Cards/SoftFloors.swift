#if DEBUG
import SwiftUI

/// EXPERIMENT: quieter backgrounds, for cards that are full of detail. Each keeps one or two things of today's: launch with
/// `-bg g1` to `g5`. Flat colours only, all from the canvas of the tournament.
enum SoftFloor: String {
    /// The curve of the wall around the floor, and one wide lane on it.
    case g1
    /// The floor alone, swept or mown in very wide lanes.
    case g2
    /// The lines of a court, very large.
    case g3
    /// The bowl in flat steps, without a seat.
    case g4
    /// A plain floor, and the shade of the stands falling across it.
    case g5

    static let current = UserDefaults.standard.string(forKey: "bg").flatMap(SoftFloor.init)
}

extension FloorDrawing {
    /// `top`: the stands are round the top right corner. A page with its own stadium at its top has no wall,
    /// and the shapes at its other end.
    func soft(_ floor: SoftFloor, in context: GraphicsContext, _ size: CGSize, top: Bool) {
        var c = context
        func ground(_ color: Color) { context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(color)) }
        if !top, floor == .g4 || floor == .g5 {
            c.translateBy(x: size.width, y: size.height)
            c.rotate(by: .degrees(180))
        }
        switch floor {
        case .g1:
            ground(tone(top ? 0.3 : 0.06))
            if top {
                let pit = place(&c, size, width: 580, x: 0.89, y: 6)
                c.fill(pit.outline(13), with: .color(accent.mix(with: canvas, by: 0.12, in: .device)))
                c.fill(pit.outline(0), with: .color(tone(0.06)))
                c.clip(to: pit.outline(0))
            }
            c.concatenate(c.transform.inverted().concatenating(context.transform))
            ring(c, x: size.width * 0.2, y: size.height + 260, r: 700, tone(0.22))
        case .g2:
            lanes(c, size)
        case .g3:
            ground(tone(0.04))
            lines(c, size)
        case .g4:
            ground(tone(0.46))
            let pit = place(&c, size, width: 500, x: 0.84, y: 128)
            for (out, by) in [(86.0, 0.32), (43, 0.19), (0, 0.06)] { c.fill(pit.outline(out), with: .color(tone(by))) }
        case .g5:
            ground(tone(0.34))
            c.translateBy(x: size.width, y: 0)
            c.scaleBy(x: -1, y: 1)
            let pit = place(&c, size, width: 1100, x: 1.3, y: -40, degrees: -38)
            c.fill(pit.outline(0), with: .color(tone(0.06)))
        }
    }

    private func ring(_ c: GraphicsContext, x: Double, y: Double, r: Double, _ color: Color) {
        c.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)), with: .color(color))
    }

    /// The tournament's own bowl, its corner at that place of the screen, its floor as wide as that.
    private func place(_ c: inout GraphicsContext, _ size: CGSize, width: Double, x: Double, y: Double, degrees: Double = -14) -> Bowl {
        let bowl = Stadium.bowl(id), floor = bowl.outline(0).boundingRect, points = width / floor.width
        c.translateBy(x: size.width * x, y: y)
        c.rotate(by: .degrees(degrees))
        c.scaleBy(x: points, y: points)
        c.translateBy(x: -floor.maxX, y: -floor.minY)
        return bowl
    }

    private func lanes(_ context: GraphicsContext, _ size: CGSize) {
        let light = tone(0.3), dark = tone(0.08), wide = 150.0
        if id.surface == .grass {
            var c = context
            c.translateBy(x: 0, y: size.height)
            c.rotate(by: .degrees(-56))
            for lane in -4..<6 { c.fill(Path(CGRect(x: -500, y: Double(lane) * wide, width: 1900, height: wide)), with: .color(lane.isMultiple(of: 2) ? light : dark)) }
        } else {
            // Clay is swept towards the player, a hard court across.
            let x = id.surface == .clay ? size.width * 0.1 : size.width + 170, y = size.height + 60
            for (index, r) in stride(from: 8 * wide, to: 0, by: -wide).enumerated() {
                ring(context, x: x, y: y, r: r, index.isMultiple(of: 2) ? light : dark)
            }
        }
    }

    /// A corner of the court, in metres.
    private func lines(_ context: GraphicsContext, _ size: CGSize) {
        var c = context
        c.translateBy(x: size.width * 0.9, y: 150)
        c.rotate(by: .degrees(-14))
        c.scaleBy(x: 74, y: 74)
        c.fill(Path(CGRect(x: -10.97, y: 0, width: 10.97, height: 23.77)), with: .color(tone(0.16)))
        let lines = Path { path in
            path.addRect(CGRect(x: -10.97, y: 0, width: 10.97, height: 23.77))
            path.addLines([CGPoint(x: -1.37, y: 0), CGPoint(x: -1.37, y: 23.77)])
            path.addLines([CGPoint(x: -1.37, y: 5.48), CGPoint(x: -9.6, y: 5.48)])
            path.addLines([CGPoint(x: -5.485, y: 5.48), CGPoint(x: -5.485, y: 23.77)])
        }
        c.stroke(lines, with: .color(tone(0.5)), lineWidth: 0.1)
    }
}
#endif

#if DEBUG
import SwiftUI

/// t4. A seat in the stands: the court in perspective over the whole card, words on the plain ground in front. A Grand Slam,
/// or the next thing to do, is a tall poster; the others are wide and low.
struct StandsCard: View {
    let facts: CardFacts
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let poster = facts.isSlam || facts.prominent, big = typeSize.isAccessibilitySize
        VStack(alignment: .leading, spacing: 3) {
            Spacer(minLength: big ? 0 : poster ? 214 : 38)
            CardName(facts.name, poster ? 42 : 28).frame(maxWidth: poster || big ? .infinity : 212, alignment: .leading)
            Text(facts.datedPlace).font(.subheadline.weight(.medium))
            if facts.status != nil { StatusChips(facts: facts, short: !poster).padding(.top, 12) }
        }
        .padding(Space.card)
        .frame(maxWidth: .infinity, alignment: .bottomLeading)
        .background(alignment: .top) {
            theme.surround(scheme).lightsOff(facts.isOver)
            if !big { StandsArt(view: poster ? .poster : .low, crowd: facts.isLive || facts.isWon).lightsOff(facts.isOver) }
        }
        .clipShape(.card)
        .glassEdge()
    }
}

/// The court from the stands, 402 points wide.
struct StandsArt: View {
    let view: StandsView
    let crowd: Bool
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme

    var body: some View {
        CardArt.image("stands \(view.key) \(crowd)", theme, scheme, size: view.size) { context, _ in
            StandsDrawing(view: view, theme: theme, scheme: scheme, crowd: crowd).draw(in: context)
        }
        .accessibilityHidden(true)
    }
}

/// Where the camera is, in metres from the middle of the near baseline: to the right, towards the net, up.
struct StandsView {
    let key: String
    let size: CGSize
    let x, y, z: Double
    /// Degrees to the right, and down.
    let yaw, pitch: Double
    let zoom: Double
    /// The middle of the camera's view in the picture.
    let centre: CGPoint
    /// From the court to the wall, on its sides.
    var side = 5.0

    static let poster = StandsView(key: "poster", size: CGSize(width: 402, height: 460), x: 0, y: -27, z: 16, yaw: 0, pitch: 21, zoom: 545, centre: CGPoint(x: 185, y: 119))
    static let low = StandsView(key: "low", size: CGSize(width: 402, height: 300), x: -13, y: -13, z: 8, yaw: 22, pitch: 14, zoom: 300, centre: CGPoint(x: 290, y: 60), side: 24)
}

private struct StandsDrawing {
    struct Point { var x, y, z: Double }

    let view: StandsView
    let theme: Theme
    let scheme: ColorScheme
    let crowd: Bool

    private static let width = 10.97, length = 23.77, alley = 1.37, service = 5.48
    /// From the court to the wall at the far end; the wall; a row of seats.
    private static let back = 7.5, wall = 1.5, depth = 0.95, rise = 0.55

    func draw(in c: GraphicsContext) {
        let look = StadiumLook[theme.id]
        let stands = theme.id == .usopen ? theme.court(scheme) : theme.surround(scheme)
        func tone(_ by: Double) -> Color { stands.mix(with: by < 0 ? .black : .white, by: abs(by), in: .device) }
        c.fill(Path(CGRect(origin: .zero, size: view.size)), with: .color(theme.canvas(scheme)))

        // The stands, from the last row to the first: each is drawn over the one behind it.
        let split = look.tiers.first.map { $0.rows * 2 } ?? 6, rows = 17
        func height(_ row: Int) -> Double { Self.wall + Double(row) * Self.rise + (row >= split ? 1.6 : 0) }
        var random = Random()
        for row in (0..<rows).reversed() {
            let near = ring(Double(row) * Self.depth, height(row)), far = ring(Double(row + 1) * Self.depth, height(row + 1))
            let up = Double(row) / Double(rows) * 0.14
            strip(near, far, tone(-0.5 + up), in: c)
            if row == split { strip(ring(Double(row) * Self.depth, height(row) - 1.6), near, tone(0.12), in: c) }
            // Its seats, between the stairs.
            let line = ring((Double(row) + 0.5) * Self.depth, height(row) + 0.35)
            var at = 0.0, next = 0.3
            var seats = Path(), people = Array(repeating: Path(), count: look.standing.count)
            for (a, b) in zip(line, line.dropFirst()) {
                let long = hypot(b.x - a.x, b.y - a.y)
                while next < at + long {
                    let t = (next - at) / long, place = Point(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t, z: a.z)
                    let stairs = next.truncatingRemainder(dividingBy: 9) < 1.1, luck = random.next()
                    if !stairs, let (point, away) = project(place) {
                        let r = 0.2 * view.zoom / away
                        let dot = CGRect(x: point.x - r, y: point.y - r, width: 2 * r, height: 2 * r)
                        if crowd, luck > 0.05 { people[pick(luck, of: people.count)].addEllipse(in: dot) } else { seats.addRoundedRect(in: dot.insetBy(dx: 0, dy: r * 0.2), cornerSize: CGSize(width: r / 3, height: r / 3)) }
                    }
                    next += 0.62
                }
                at += long
            }
            c.fill(seats, with: .color(tone(-0.12 + up)))
            for (path, color) in zip(people, look.seated) { c.fill(path, with: .color(color)) }
        }

        // The ground, the wall at its foot, then the court.
        polygon(ring(0, 0), theme.surround(scheme), in: c)
        strip(ring(0, 0), ring(0, Self.wall), theme.wall(scheme), in: c)
        strip(ring(0, Self.wall), ring(0, Self.wall + 0.16), .white.opacity(0.8), in: c)
        let w = Self.width / 2, l = Self.length, s = w - Self.alley
        polygon(flat(-w, 0, w, l), theme.court(scheme), in: c)
        // Late in the day: the shade of the stands on the left.
        var shade = c
        shade.opacity = 0.2
        polygon([Point(x: -40, y: -60, z: 0), Point(x: -7.5, y: -60, z: 0), Point(x: -4.6, y: l + Self.back - 9, z: 0), Point(x: 0, y: l + Self.back, z: 0), Point(x: -40, y: l + Self.back, z: 0)], .black, in: shade)

        let white = Color.white.opacity(scheme == .dark ? 0.86 : 0.97), t = 0.055
        for x in [-w, w, -s, s] { polygon(flat(x - t, 0, x + t, l), white, in: c) }
        for y in [0, l] { polygon(flat(-w - t, y - 1.6 * t, w + t, y + 1.6 * t), white, in: c) }
        for y in [l / 2 - 6.4, l / 2 + 6.4] { polygon(flat(-s, y - 1.3 * t, s, y + 1.3 * t), white, in: c) }
        polygon(flat(-t, l / 2 - 6.4, t, l / 2 + 6.4), white, in: c)
        polygon(flat(-t, 0, t, 0.5), white, in: c)
        // The net, and its shadow.
        let edge = w + 0.9, net = l / 2
        polygon(flat(-edge, net - 1.1, edge, net), .black.opacity(0.18), in: c)
        polygon([Point(x: -edge, y: net, z: 0), Point(x: edge, y: net, z: 0), Point(x: edge, y: net, z: 1), Point(x: -edge, y: net, z: 1)], .black.opacity(0.35), in: c)
        polygon([Point(x: -edge, y: net, z: 0.86), Point(x: edge, y: net, z: 0.86), Point(x: edge, y: net, z: 1.03), Point(x: -edge, y: net, z: 1.03)], .white, in: c)
        for x in [-edge, edge] { polygon([Point(x: x - 0.06, y: net, z: 0), Point(x: x + 0.06, y: net, z: 0), Point(x: x + 0.06, y: net, z: 1.1), Point(x: x - 0.06, y: net, z: 1.1)], .white, in: c) }
    }

    private func pick(_ luck: Double, of count: Int) -> Int { Int(luck * 997) % count }

    private func flat(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) -> [Point] {
        [Point(x: x1, y: y1, z: 0), Point(x: x2, y: y1, z: 0), Point(x: x2, y: y2, z: 0), Point(x: x1, y: y2, z: 0)]
    }

    /// The line around the ground, `o` metres behind the wall: up the left side, across the far end, down the right side. The
    /// near end is behind the camera.
    private func ring(_ o: Double, _ z: Double) -> [Point] {
        let x = Self.width / 2 + view.side + o, y = Self.length + Self.back + o, r = 5 + o
        func corner(_ cx: Double, _ from: Double) -> [Point] {
            (0...10).map { step in
                let angle = Angle.degrees(from - 9 * Double(step)).radians
                return Point(x: cx + r * cos(angle), y: y - r + r * sin(angle), z: z)
            }
        }
        return [Point(x: -x, y: -40, z: z)] + corner(-x + r, 180) + corner(x - r, 90) + [Point(x: x, y: -40, z: z)]
    }

    // MARK: On the picture

    /// To the right, up, and away from the camera.
    private func seen(_ p: Point) -> Point {
        let yaw = Angle.degrees(view.yaw).radians, pitch = Angle.degrees(view.pitch).radians
        let dx = p.x - view.x, dy = p.y - view.y, dz = p.z - view.z
        let ahead = sin(yaw) * dx + cos(yaw) * dy
        return Point(x: cos(yaw) * dx - sin(yaw) * dy, y: ahead * sin(pitch) + dz * cos(pitch), z: ahead * cos(pitch) - dz * sin(pitch))
    }

    private func onPicture(_ p: Point) -> CGPoint { CGPoint(x: view.centre.x + view.zoom * p.x / p.z, y: view.centre.y - view.zoom * p.y / p.z) }

    private func project(_ p: Point) -> (CGPoint, away: Double)? {
        let p = seen(p)
        return p.z > 2 ? (onPicture(p), p.z) : nil
    }

    private func polygon(_ points: [Point], _ color: Color, in c: GraphicsContext) {
        // What is behind the camera is cut off.
        let near = 1.0, points = points.map(seen)
        var kept: [Point] = []
        for (a, b) in zip(points, points.dropFirst() + points.prefix(1)) {
            if a.z > near { kept.append(a) }
            if (a.z > near) != (b.z > near) {
                let t = (near - a.z) / (b.z - a.z)
                kept.append(Point(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t, z: near))
            }
        }
        guard kept.count > 2 else { return }
        c.fill(Path { $0.addLines(kept.map(onPicture)); $0.closeSubpath() }, with: .color(color))
    }

    /// Between two lines, wall by wall.
    private func strip(_ low: [Point], _ high: [Point], _ color: Color, in c: GraphicsContext) {
        for i in 1..<low.count { polygon([low[i - 1], low[i], high[i], high[i - 1]], color, in: c) }
    }
}
#endif

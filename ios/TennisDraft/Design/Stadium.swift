import SwiftUI

/// The brand's stadium seen from above, in the colours of the court: a full bowl, and the name on the court.
/// Drawn on the brand board's own points (a 390 x 844 screen), then scaled to the frame it is given.
struct Stadium: View {
    /// A wave going once round the bowl.
    struct Wave { let start: Date, duration: Double }

    /// Time that only passes while the crowd is drawn, from its first frame: a stall delays the crowd, it does not skip it.
    final class Clock {
        private(set) var now = Date(timeIntervalSinceReferenceDate: 0)
        private var last: Date?

        func tick(_ date: Date) -> Date {
            if let last { now += min(1 / 30, max(0, date.timeIntervalSince(last))) }
            last = date
            return now
        }
    }

    /// When the crowd starts to come in; nil: everyone is seated.
    var arrival: Date?
    var wave: Wave?
    /// The clock `arrival` and `wave` are set on; nil: the real one.
    var clock: Clock?
    @Environment(\.theme) private var theme

    /// The bowl and its shadow, on the board.
    static let board = CGRect(x: -80, y: 2, width: 550, height: 840)

    var body: some View {
        let colors = StadiumColors[theme.id]
        ZStack {
            Canvas { context, size in
                context.toBoard(size)
                drawBowl(in: context, colors)
            }
            TimelineView(.animation(paused: arrival == nil && wave == nil)) { timeline in
                Canvas { context, size in
                    context.toBoard(size)
                    drawCrowd(in: context, colors, at: clock?.tick(timeline.date) ?? timeline.date)
                }
            }
        }
        .aspectRatio(Self.board.size, contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: "Tennis Draft"))
    }

    // MARK: The bowl

    private func drawBowl(in context: GraphicsContext, _ colors: StadiumColors) {
        let cream = GraphicsContext.Shading.color(StadiumColors.cream), ink = GraphicsContext.Shading.color(StadiumColors.ink)
        let concourse = GraphicsContext.Shading.color(colors.concourse), stand = GraphicsContext.Shading.color(colors.stand)
        func fill(_ offset: CGFloat, _ shading: GraphicsContext.Shading) { context.fill(Bowl.ring(offset), with: shading) }
        /// What a ring's edge throws on the ground inside it.
        func shadow(_ offset: CGFloat, x: CGFloat, y: CGFloat, opacity: Double) {
            let ring = Bowl.ring(offset)
            context.fill(ring.subtracting(ring.offsetBy(dx: x, dy: y)), with: .color(StadiumColors.ink.opacity(opacity)))
        }

        context.fill(Bowl.ring(162.6).offsetBy(dx: 16, dy: 20), with: .color(StadiumColors.ink.opacity(0.35)))
        fill(159.6, cream)
        fill(155.6, concourse)
        context.stroke(Bowl.spokes(from: 151.6, to: 155.6, perSection: 3), with: cream, lineWidth: 1.6)
        fill(148.6, stand)
        fill(115.8, concourse)
        shadow(115.8, x: 7, y: 9, opacity: 0.3)
        fill(98.8, stand)
        for (from, to) in [(65.0, 98.8), (115.8, 148.6)] {
            context.stroke(Bowl.spokes(from: from, to: to), with: concourse, lineWidth: 6.5)
            let steps = StrokeStyle(lineWidth: 6.4, dash: [1, 3.4])
            context.stroke(Bowl.spokes(from: from + 3.9, to: from + 27), with: .color(colors.stand.opacity(0.75)), style: steps)
        }
        // The gates between the two tiers.
        let gates = Bowl.spokes(from: 107.8, to: 130.2, shift: 0.5)
        context.stroke(gates, with: cream, lineWidth: 15)
        context.stroke(gates, with: ink, lineWidth: 10.5)
        fill(64.5, cream)
        fill(63, .color(colors.wall))
        context.stroke(Bowl.boards, with: .color(StadiumColors.cream.opacity(0.8)), lineWidth: 2.1)
        fill(56, .color(colors.surround))

        let court = CGRect(x: 89, y: 192.3, width: 212, height: 459.4)
        context.fill(Path(court), with: .color(colors.court))
        shadow(56, x: 20, y: 26, opacity: 0.26)
        var lines = Path(court)
        for x in [115.5, 274.5] { lines.addLines([CGPoint(x: x, y: court.minY), CGPoint(x: x, y: court.maxY)]) }
        for y in [298.3, 545.7] { lines.addLines([CGPoint(x: 115.5, y: y), CGPoint(x: 274.5, y: y)]) }
        for (y, end) in [(court.minY, 202.3), (court.maxY, 641.7)] { lines.addLines([CGPoint(x: 195, y: y), CGPoint(x: 195, y: end)]) }
        context.stroke(lines, with: cream, lineWidth: 4)
        context.draw(Image(.courtName), in: CGRect(x: 127.5, y: 311.09, width: 134.98, height: 222.6))
        let net = Path { $0.addLines([CGPoint(x: 75, y: 422), CGPoint(x: 315, y: 422)]) }
        context.stroke(net, with: ink, lineWidth: 8)
        context.stroke(net, with: cream, lineWidth: 2.6)
    }

    // MARK: The crowd

    /// One path per colour, so that the 1,100 people of a frame are only 8 fills.
    private func drawCrowd(in context: GraphicsContext, _ colors: StadiumColors, at now: Date) {
        var shadows = Path()
        var clothes = Array(repeating: Path(), count: colors.crowd.count)
        for seat in Bowl.seats {
            var size = 3.6, up = 0.0
            if let arrival {
                // Section after section around the bowl, everyone a little early or late; each pops in.
                let here = min(1, (now.timeIntervalSince(arrival) - seat.turn * 0.42 - seat.luck * 0.18) / 0.15)
                if here <= 0 { continue }
                size *= here * (2.1 - 1.1 * here)
            }
            if let wave {
                let crest = now.timeIntervalSince(wave.start) / wave.duration * 1.2 - 0.1
                let near = max(0, 1 - abs(crest - seat.turn) / 0.09)
                up = near * near * (3 - 2 * near)
            }
            let radius = size * (1 + up * 0.34)
            shadows.addCircle(x: seat.x + 1.2 + up * 3, y: seat.y + 1.5 + up * 3.4, radius: radius)
            clothes[seat.color].addCircle(x: seat.x + seat.out.dx * up * 3.6, y: seat.y + seat.out.dy * up * 3.6, radius: radius)
        }
        context.fill(shadows, with: .color(colors.shade))
        for (path, color) in zip(clothes, colors.crowd) { context.fill(path, with: .color(color)) }
    }
}

/// The bowl's geometry. Every ring is the same rounded rectangle, `offset` points out from a core; the stands are
/// 32 sections round it: 3 on a short side, 7 on a long side and 3 in each corner.
private nonisolated enum Bowl {
    static let core = CGRect(x: 104, y: 186, width: 182, height: 472)

    struct Seat {
        let x, y: Double
        /// Away from the court.
        let out: CGVector
        /// The place round the bowl, 0 to 1.
        let turn: Double
        let color: Int
        let luck: Double
    }

    static func ring(_ offset: CGFloat) -> Path {
        Path(roundedRect: core.insetBy(dx: -offset, dy: -offset), cornerRadius: offset, style: .circular)
    }

    /// The point `section` sections clockwise from the top left (2.5: the middle of the third), and the way out from there.
    static func spot(_ section: Double, _ offset: Double) -> (point: CGPoint, out: CGVector) {
        let corners = [CGPoint(x: core.minX, y: core.minY), CGPoint(x: core.maxX, y: core.minY), CGPoint(x: core.maxX, y: core.maxY), CGPoint(x: core.minX, y: core.maxY)]
        var left = section, side = 0
        while left >= length(side) + 3 { left -= length(side) + 3; side += 1 }
        let along = min(1, left / length(side)), angle = Double(side - 1) * .pi / 2 + max(0, left - length(side)) * .pi / 6
        let from = corners[side], to = corners[(side + 1) % 4], out = CGVector(dx: cos(angle), dy: sin(angle))
        return (CGPoint(x: from.x + (to.x - from.x) * along + out.dx * offset, y: from.y + (to.y - from.y) * along + out.dy * offset), out)
    }

    private static func length(_ side: Int) -> Double { side % 2 == 0 ? 3 : 7 }

    /// Short lines across the stands, one at each section or more.
    static func spokes(from: Double, to: Double, shift: Double = 0, perSection: Int = 1) -> Path {
        Path { path in
            for index in 0..<32 * perSection {
                let section = Double(index) / Double(perSection) + shift
                path.addLines([spot(section, from).point, spot(section, to).point])
            }
        }
    }

    /// The white dashes of the advertising boards, two per section on the straights.
    static let boards = Path { path in
        for section in 0..<32 {
            for place in [0.27, 0.73] {
                let (point, out) = spot(Double(section) + place, 59.5)
                guard abs(out.dx * out.dy) < 0.001 else { continue }
                path.addLines([CGPoint(x: point.x - out.dy * 9, y: point.y + out.dx * 9), CGPoint(x: point.x + out.dy * 9, y: point.y - out.dx * 9)])
            }
        }
    }

    /// Six rows of people, always the same ones.
    static let seats: [Seat] = {
        var seed: UInt64 = 7
        func random() -> Double {
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Double(seed >> 40) / Double(1 << 24)
        }
        /// How many of each colour of `StadiumColors.crowd` in 100 people, added up.
        let shares = [13.0, 20, 27, 35, 39, 52, 100]
        /// Each row's distance, and the room it leaves on each side of a gate.
        let rows = [(71.8, 0.0), (81.4, 0), (91, 0), (123.5, 11), (133.1, 7), (142.7, 0)]
        var seats: [Seat] = []
        for (row, gate) in rows {
            for section in 0..<32 {
                let from = spot(Double(section) + 0.001, row).point, to = spot(Double(section) + 0.999, row).point
                let width = hypot(to.x - from.x, to.y - from.y), count = Int((width - 14) / 7.7) + 1 // 7 points from the aisles
                for index in 0..<count {
                    let along = 7 + (width - 14) * Double(index) / Double(count - 1)
                    if abs(along - width / 2) < gate { continue }
                    let place = Double(section) + along / width, (point, out) = spot(place, row), dress = random() * 100
                    seats.append(Seat(
                        x: point.x + random() - 0.5, y: point.y + random() - 0.5, out: out, turn: place / 32,
                        color: shares.firstIndex { dress < $0 }!, luck: random()
                    ))
                }
            }
        }
        return seats
    }()
}

/// What the stadium is painted with, court by court: the values of the brand boards. Rome, Canada, Cincinnati and Paris
/// are not on them: same recipe, from the website's colours for these courts.
struct StadiumColors {
    static let ink = Color(hex: 0x1d1a2b), cream = Color(hex: 0xfbf6ea)

    /// The ground around the stadium.
    let ground: Color
    fileprivate let concourse, stand, shade, wall, surround, court: Color
    /// Clothes, in the order of the shares in `Bowl.seats`.
    fileprivate let crowd: [Color]

    private init(
        _ ground: UInt32, concourse: UInt32, stand: UInt32, shade: UInt32, wall: UInt32, surround: UInt32, court: UInt32,
        crowd tint: UInt32, _ pale: UInt32, _ third: UInt32? = nil
    ) {
        self.ground = Color(hex: ground)
        self.concourse = Color(hex: concourse)
        self.stand = Color(hex: stand)
        self.shade = Color(hex: shade)
        self.wall = Color(hex: wall)
        self.surround = Color(hex: surround)
        self.court = Color(hex: court)
        crowd = [Self.ink, Color(hex: third ?? wall), Color(hex: pale), Color(hex: 0xdfe3ea), Color(hex: 0xe4e65a), Color(hex: tint), Self.cream]
    }

    static subscript(id: Theme.ID) -> StadiumColors { all[id]! }

    private static let all: [Theme.ID: StadiumColors] = [
        .clay: .init(0x154233, concourse: 0xd1a899, stand: 0x863210, shade: 0x632820, wall: 0x245645, surround: 0xb35635, court: 0xb35635, crowd: 0xe78e6f, 0xdec3b6),
        .wimbledon: .init(0x102e1a, concourse: 0xaab49c, stand: 0x325523, shade: 0x294027, wall: 0x1f412a, surround: 0x547b45, court: 0x547b45, crowd: 0x89ae7b, 0xb8a2d8, 0x6b4d9e),
        .usopen: .init(0x315736, concourse: 0xcdcac5, stand: 0x2c4063, shade: 0x25314d, wall: 0x406c46, surround: 0x57784d, court: 0x537499, crowd: 0x88a7cb, 0xc7c9cb),
        .ao: .init(0x255b44, concourse: 0xa2a9b2, stand: 0x07345b, shade: 0x142948, wall: 0x337056, surround: 0x2b5884, court: 0x3476ab, crowd: 0x70aadd, 0xc3cad1),
        .shanghai: .init(0x265743, concourse: 0xa7a1a9, stand: 0x271847, shade: 0x22193b, wall: 0x346c55, surround: 0x48396f, court: 0x7b65ac, crowd: 0xad9ade, 0xcec6d1),
        .montecarlo: .init(0x143358, concourse: 0xcda99a, stand: 0x803717, shade: 0x5f2b22, wall: 0x224671, surround: 0xac5b3a, court: 0xac5b3a, crowd: 0xdf9273, 0xdcc4b7),
        .indianwells: .init(0x264c39, concourse: 0xafa9b4, stand: 0x403561, shade: 0x322a4c, wall: 0x35604a, surround: 0x63588a, court: 0x5172a8, crowd: 0x86a6da, 0xc6c9d0),
        .madrid: .init(0x621d3d, concourse: 0xd0a89a, stand: 0x853317, shade: 0x622922, wall: 0x7c2c50, surround: 0xb2573a, court: 0xb2573a, crowd: 0xe68f73, 0xdec4b7),
        .miami: .init(0x255b54, concourse: 0xa4b3af, stand: 0x115158, shade: 0x183d46, wall: 0x337068, surround: 0x38777e, court: 0x4275a6, crowd: 0x7aa9d8, 0xc4c9cf),
        .rome: .init(0x223f2e, concourse: 0xcbaa9c, stand: 0x7b3a1b, shade: 0x5c2d24, wall: 0x32523f, surround: 0xa75e3e, court: 0xa75e3e, crowd: 0xda9577, 0xdac5b8),
        .canada: .init(0x294f37, concourse: 0xa3a7b2, stand: 0x102644, shade: 0x17213a, wall: 0x396348, surround: 0x344a6d, court: 0x4c73a8, crowd: 0x81a7da, 0xc5c9d0),
        .cincinnati: .init(0x315c36, concourse: 0xcdcac5, stand: 0x273f6b, shade: 0x22304f, wall: 0x417146, surround: 0x4d7751, court: 0x4e73a4, crowd: 0x83a6d6, 0xc6c9ce),
        .paris: .init(0x295641, concourse: 0x9fa3ad, stand: 0x161c2b, shade: 0x12141f, wall: 0x386a52, surround: 0x2a3347, court: 0x35435f, crowd: 0x8da2c8, 0xc9cdd6),
    ]
}

private extension GraphicsContext {
    /// Draws in the board's points from here on.
    mutating func toBoard(_ size: CGSize) {
        scaleBy(x: size.width / Stadium.board.width, y: size.height / Stadium.board.height)
        translateBy(x: -Stadium.board.minX, y: -Stadium.board.minY)
    }
}

private extension Path {
    mutating func addCircle(x: Double, y: Double, radius: Double) {
        addEllipse(in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
    }
}

#Preview {
    ScrollView(.horizontal) {
        HStack {
            ForEach(Theme.ID.allCases, id: \.self) { id in
                Stadium().environment(\.theme, Theme[id]).background(StadiumColors[id].ground)
            }
        }
    }
}

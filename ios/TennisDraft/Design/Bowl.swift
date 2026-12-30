import SwiftUI

/// The shape of a stadium (`StadiumLook`) turned into paths and seats: the website's recipe (src/components/court/bowl.ts).
/// Lengths are in stadium units, where a row of seats is 8.8 deep; the origin is the centre of the court.
///
/// The pit, the floor inside the stands, is a ring of walls: four sides, and between them round or faceted corners. A place
/// in the stands is given by its wall, `d` along it (0 in its middle) and `o` outwards from the pit.
nonisolated struct Bowl {
    struct Seat {
        let x, y, radius: Double
        /// Away from the centre.
        let out: CGVector
        /// The place around the bowl, 0 to 1 clockwise from the right.
        let turn: Double
        /// Index in `people`.
        let person: Int
        let luck: Double
    }

    struct Tier {
        var floor = Path(), seats = Path(), ribs = Path(), stairs = Path(), doors = Path()
        /// How far the middle of each row of seats is from the pit.
        var rows: [Double] = []
    }

    /// The screen the stadium is made for: it touches both sides, and the court's size is set in points of that screen.
    static let screen = 390.0
    static let court = CGSize(width: 212, height: 459.4)
    static let stair = 7.0, rim = 18.0, wall = 9.0
    private static let row = 8.8, seat = 7.4, dot = 6.3
    /// Between the sidelines and the wall, in points of the screen.
    private static let gap = 11.0
    /// Share of each kind of people: cream, ink, the three shirts of the tournament, pale grey, and more cream.
    private static let people = [0.5, 0.13, 0.12, 0.08, 0.06, 0.07, 0.04]

    /// Points of the screen in one unit.
    let scale: Double
    private(set) var bounds = CGRect.zero
    /// The points of its outer edge.
    private(set) var edge: [CGPoint] = []
    private(set) var tiers: [Tier] = []
    private(set) var seats: [Seat] = []
    private(set) var boards = Path()
    private let walls: [Wall]

    /// The stadium with its shadow, and as much room on the other sides: in points of the screen.
    var board: CGRect { bounds.insetBy(dx: -23, dy: -23).applying(CGAffineTransform(scaleX: scale, y: scale)) }

    @MainActor init(_ look: StadiumLook) { self.init(pit: look.pit, tiers: look.tiers) }

    /// `scale`: nil makes the stands as deep as the screen allows; with a number, more rows make a bigger stadium.
    init(pit: StadiumLook.Pit, tiers shape: [StadiumLook.Tier], scale wanted: Double? = nil) {
        // Each tier: its walkway, its first row, and its end.
        var levels: [Level] = [], at = Self.wall + 4
        for tier in shape {
            let walk = levels.isEmpty ? 0.0 : shape.count > 2 ? 9 : 14
            levels.append(Level(tier: tier, walkway: at, first: at + walk, end: at + walk + Double(tier.rows) * Self.row + 3))
            at = levels.last!.end
        }

        // The court keeps its size, and the stands take what is left on its sides.
        let court = Self.court, width = court.width + 2 * Self.gap
        let depth = (levels.last { $0.tier.sides.contains(.left) } ?? levels[0]).end + Self.rim
        scale = wanted ?? (Self.screen - 2 - width) / 2 / depth
        // As rounded as the wide stadium, and enough room at both ends for the corners of the court.
        let corner = min(80, 0.73 * pit.corner * width / pit.height)
        let end = max(14, 3 + corner - max(0, corner * corner - (corner - Self.gap) * (corner - Self.gap)).squareRoot())
        walls = Wall.ring(width: width / scale, height: (court.height + 2 * end) / scale, corner: corner / scale, facets: pit.facets)

        var random = Random()
        for (index, level) in levels.enumerated() { build(level, isFirst: index == 0, &random) }
        // The advertising boards: dashes that never go over a corner.
        let o = Self.wall / 2
        for wall in walls {
            let count = (2 * wall.half(o) / 46).rounded()
            for i in 0..<Int(count) {
                let middle = (Double(i) + 0.5) * 2 * wall.half(o) / count - wall.half(o)
                boards.addLines([-9, 0, 9].map { wall.at(middle + $0, o) })
            }
        }
    }

    /// The line around the pit, `o` away from it.
    func outline(_ o: Double) -> Path {
        var path = Path()
        path.addPolygon(Run(stretches: walls.map { Stretch(wall: $0) }, closed: true).line(o))
        return path
    }

    private mutating func build(_ level: Level, isFirst: Bool, _ random: inout Random) {
        let runs = runs(of: level.tier), first = level.first, end = level.end
        let from = isFirst ? first - 4 : first - 3 // the seats' floor starts just before the first row
        var tier = Tier()
        tier.rows = (0..<level.tier.rows).map { first + (Double($0) + 0.5) * Self.row }
        for run in runs {
            tier.floor.addPath(run.area(level.walkway - 6, end))
            tier.seats.addPath(run.area(from, end))
        }
        for run in self.runs(of: level.tier, grow: Self.rim / 2) { tier.ribs.addPath(run.area(level.walkway - Self.rim / 2, end + Self.rim / 2)) }
        for run in self.runs(of: level.tier, grow: Self.rim) {
            let line = run.line(end + Self.rim)
            edge += line
            for point in line { bounds = bounds.union(CGRect(origin: point, size: .zero)) }
        }

        for run in runs {
            for (index, stretch) in run.stretches.enumerated() {
                let wall = stretch.wall, count = stretch.blocks(level)
                /// Where the i-th stair is. Stairs go straight up from the pit: they fan out in a round corner, and stay
                /// square to a straight wall.
                func stair(_ i: Int, _ o: Double) -> Double {
                    if i == 0 { return stretch.start(o) }
                    if i == count { return stretch.end(o) }
                    let o = wall.radius == nil ? first : o
                    return stretch.start(o) + (stretch.end(o) - stretch.start(o)) * Double(i) / Double(count)
                }
                for block in 0..<count {
                    if run.closed || index + block > 0 {
                        tier.stairs.addLines([from + 1, end].map { wall.at(stair(block, $0), $0) })
                    }
                    /// The middle of the block's door. Square to the wall: on a straight one, the middle of the first row.
                    func door(_ o: Double) -> Double {
                        let o = wall.radius == nil ? first : o
                        return (stair(block, o) + stair(block + 1, o)) / 2
                    }
                    let hasDoor = first - level.walkway >= 14 && stair(block + 1, first) - stair(block, first) > 38
                    if hasDoor { tier.doors.addLines([first - 9, first + Self.row * 1.4].map { wall.at(door($0), $0) }) }

                    /// Half the width a stair takes in a row: more when it is slanted.
                    func half(_ i: Int) -> Double {
                        Self.stair / 2 * (wall.radius == nil ? hypot(1, stair(i, 1) - stair(i, 0)) : 1) + 0.75
                    }
                    for row in 0..<level.tier.rows {
                        let o = first + (Double(row) + 0.5) * Self.row
                        let left = stair(block, o) + half(block) + Self.dot * 0.45
                        let room = stair(block + 1, o) - half(block + 1) - Self.dot * 0.45 - left
                        if room < -1 { continue }
                        let people = Int((room / Self.seat + 0.35).rounded(.down)) + 1
                        for person in 0..<people {
                            let d = people > 1 ? left + Double(person) * room / Double(people - 1) : left + room / 2
                            if hasDoor, row < 2, abs(d - door(o)) < 9 { continue }
                            if random.next() < 0.012 { continue } // an empty seat
                            sit(at: wall.at(d, o), &random)
                        }
                    }
                }
            }
        }
        tiers.append(tier)
    }

    private mutating func sit(at place: CGPoint, _ random: inout Random) {
        let x = place.x + random.next() * 1.1 - 0.55, y = place.y + random.next() * 1.1 - 0.55, far = hypot(x, y)
        let size = [0.92, 1, 1.06][Int(random.next() * 3)]
        var luck = random.next(), person = 0
        while person < Self.people.count - 1, luck >= Self.people[person] { luck -= Self.people[person]; person += 1 }
        // Flattened, so that a wave goes round an upright bowl at an even speed.
        let turn = (atan2(y * 0.6, x) / (2 * .pi) + 1).truncatingRemainder(dividingBy: 1)
        seats.append(Seat(x: x, y: y, radius: Self.dot / 2 * size, out: CGVector(dx: x / far, dy: y / far), turn: turn, person: person, luck: random.next()))
    }

    /// The stands of a tier, clockwise. `grow` makes their flat ends longer, to draw the rim.
    private func runs(of tier: StadiumLook.Tier, grow: Double = 0) -> [Run] {
        let has = walls.map { tier.sides.contains($0.side) }, count = walls.count
        let closed = !tier.apart && !has.contains(false)
        // Start on a wall whose neighbour before is missing, so that no run is cut in two.
        let shift = closed || tier.apart ? 0 : has.indices.first { has[$0] && !has[($0 + count - 1) % count] }!
        var runs: [Run] = []
        for i in (0..<count).map({ ($0 + shift) % count }) where has[i] {
            let opens = tier.apart || !has[(i + count - 1) % count], stops = tier.apart || !has[(i + 1) % count]
            let flat = walls[i].half(0) + tier.ends + grow
            if opens || runs.isEmpty { runs.append(Run(stretches: [], closed: closed)) }
            runs[runs.count - 1].stretches.append(Stretch(wall: walls[i], flatStart: opens ? -flat : nil, flatEnd: stops ? flat : nil))
        }
        return runs
    }
}

private nonisolated struct Level {
    let tier: StadiumLook.Tier
    let walkway, first, end: Double
}

private nonisolated struct Wall {
    let side: StadiumLook.Side
    /// The middle of its foot, or the centre of a round corner.
    let centre: CGPoint
    /// Where it faces, outwards.
    let angle: Double
    /// Half its length at the pit, and what it gains for each unit outwards. Not for a round corner.
    var length = 0.0, slope = 0.0
    /// Of a round corner.
    var radius: Double?

    func at(_ d: Double, _ o: Double) -> CGPoint {
        if let radius {
            let angle = angle + d / (radius + o)
            return CGPoint(x: centre.x + (radius + o) * cos(angle), y: centre.y + (radius + o) * sin(angle))
        }
        return CGPoint(x: centre.x + cos(angle) * o - sin(angle) * d, y: centre.y + sin(angle) * o + cos(angle) * d)
    }

    /// Half its length, `o` away from the pit: neighbours meet there.
    func half(_ o: Double) -> Double { radius.map { ($0 + o) * .pi / 4 } ?? length + slope * o }

    /// The walls of a pit, clockwise from the top.
    static func ring(width: Double, height: Double, corner: Double, facets: Int?) -> [Wall] {
        let turn = facets.map { .pi / 2 / Double($0 + 1) } ?? 0, slope = tan(turn / 2) // `turn`: between two walls
        let sides: [(StadiumLook.Side, StadiumLook.Side)] = [(.top, .topRight), (.right, .bottomRight), (.bottom, .bottomLeft), (.left, .topLeft)]
        return sides.enumerated().flatMap { index, sides in
            let facing = Double(index - 1) * .pi / 2, nx = cos(facing).rounded(), ny = sin(facing).rounded()
            let side = Wall(
                side: sides.0, centre: CGPoint(x: nx * width / 2, y: ny * height / 2), angle: facing,
                length: (nx == 0 ? width : height) / 2 - corner + corner * slope, slope: slope
            )
            // The corner that follows.
            let centre = CGPoint(x: (nx - ny) * (width / 2 - corner), y: (ny + nx) * (height / 2 - corner))
            guard let facets else { return [side, Wall(side: sides.1, centre: centre, angle: facing + .pi / 4, radius: corner)] }
            return [side] + (0..<facets).map { facet in
                let angle = facing + Double(facet + 1) * turn
                let foot = CGPoint(x: centre.x + corner * cos(angle), y: centre.y + corner * sin(angle))
                return Wall(side: sides.1, centre: foot, angle: angle, length: corner * slope, slope: slope)
            }
        }
    }
}

/// A wall in a tier. A stand that stops has flat ends, whatever the row.
private nonisolated struct Stretch {
    let wall: Wall
    var flatStart: Double?
    var flatEnd: Double?

    func start(_ o: Double) -> Double { flatStart ?? -wall.half(o) }
    func end(_ o: Double) -> Double { flatEnd ?? wall.half(o) }

    /// How many blocks of seats it is cut into.
    func blocks(_ level: Level) -> Int {
        let middle = (level.first + level.end) / 2, wanted = Int(((end(middle) - start(middle)) / level.tier.aisle).rounded())
        return wall.radius == nil ? max(1, wanted) : level.tier.corner ?? max(2, wanted)
    }
}

/// Stands that touch, clockwise. `closed`: all around.
private nonisolated struct Run {
    var stretches: [Stretch]
    let closed: Bool

    /// The line of the stands, `o` away from the pit.
    func line(_ o: Double) -> [CGPoint] {
        stretches.flatMap { stretch in
            let start = stretch.start(o), end = stretch.end(o), steps = stretch.wall.radius == nil ? 1 : 24
            return (0...steps).map { stretch.wall.at(start + (end - start) * Double($0) / Double(steps), o) }
        }
    }

    /// Between two distances from the pit, to fill with the even-odd rule.
    func area(_ from: Double, _ to: Double) -> Path {
        var path = Path()
        if closed {
            path.addPolygon(line(to))
            path.addPolygon(line(from))
        } else {
            path.addPolygon(line(to) + line(from).reversed())
        }
        return path
    }
}

/// Always the same numbers (mulberry32, as on the website): the same crowd every time.
nonisolated struct Random {
    private var seed: UInt32 = 4

    mutating func next() -> Double {
        seed &+= 0x6d2b79f5
        var t = (seed ^ (seed >> 15)) &* (1 | seed)
        t = (t &+ ((t ^ (t >> 7)) &* (61 | t))) ^ t
        return Double(t ^ (t >> 14)) / 4_294_967_296
    }
}

private nonisolated extension Path {
    mutating func addPolygon(_ points: [CGPoint]) {
        addLines(points)
        closeSubpath()
    }
}

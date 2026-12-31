import SwiftUI

/// One stadium per tournament, seen from above: the shape of its stands and its colours. The values are the website's
/// (src/components/court/stadiums.ts), in its version for phones: upright, with a third of the rows.
struct StadiumLook {
    nonisolated enum Side: CaseIterable { case top, topRight, right, bottomRight, bottom, bottomLeft, left, topLeft }

    /// The floor inside the stands, as measured on the wide stadium of the website.
    nonisolated struct Pit: Hashable {
        let height, corner: Double
        /// How many straight walls cut each corner (0: square, 1: octagon); nil: round.
        var facets: Int?
    }

    /// Stands, from the court up.
    nonisolated struct Tier: Hashable {
        let rows: Int
        /// Wanted width of a block of seats, between two stairs.
        let aisle: Double
        /// Blocks in a round corner; nil: from `aisle`.
        var corner: Int?
        /// The sides that have this tier.
        var sides = Set(Side.allCases)
        /// One separate stand per wall, that do not meet.
        var apart = false
        /// How far a stand goes past the side of the pit, where it stops.
        var ends = 0.0
    }

    static let ink = Color(hex: 0x1d1a2b), cream = Color(hex: 0xfbf6ea)

    let pit: Pit
    let tiers: [Tier]
    /// Around the stadium.
    let ground: Color
    // The eye goes to the court: everything in the stands fades into the colour of the seats.
    /// Rim, walkways and stairs.
    let concrete: Color
    let doors: Color
    let seats: Color
    /// Courtside wall.
    let wall: Color
    /// Around the court, which has the theme's colour.
    let surround: Color
    /// What people wear, in the order of `Bowl.people`, seated and standing up in a wave. No yellow: it is for the ball.
    let seated, standing: [Color]

    private init(
        _ pit: Pit, _ tiers: [Tier],
        ground: UInt32, concrete: UInt32, seats: UInt32, wall: UInt32, surround: UInt32, shirts: [UInt32]
    ) {
        self.pit = pit
        self.tiers = tiers
        self.ground = Color(hex: ground)
        let seats = Color(hex: seats)
        self.concrete = Color(hex: concrete).mix(with: seats, by: 0.45, in: .device)
        doors = Self.ink.mix(with: seats, by: 0.55, in: .device)
        self.seats = seats
        self.wall = Color(hex: wall)
        self.surround = Color(hex: surround)
        standing = [Self.cream, Self.ink] + shirts.map { Color(hex: $0) } + [Color(hex: 0xdfe3ea), Self.cream]
        seated = standing.map { $0.mix(with: seats, by: 0.5, in: .device) }
    }

    static subscript(id: Theme.ID) -> StadiumLook {
        all[id] ?? all[id.surface == .clay ? .clay : id.surface == .grass ? .wimbledon : .ao]!
    }

    private static let all: [Theme.ID: StadiumLook] = [
        // Court Philippe-Chatrier: two even tiers, round corners.
        .clay: StadiumLook(
            Pit(height: 380, corner: 84), [Tier(rows: 3, aisle: 92, corner: 3), Tier(rows: 3, aisle: 92, corner: 3)],
            ground: 0x154233, concrete: 0xd1a899, seats: 0x863210, wall: 0x245645, surround: 0xb35635, shirts: [0xe78e6f, 0x245645, 0xdec3b6]
        ),
        // Arthur Ashe: a big octagon, three tiers.
        .usopen: StadiumLook(
            Pit(height: 390, corner: 120, facets: 1), [Tier(rows: 2, aisle: 70), Tier(rows: 2, aisle: 84), Tier(rows: 3, aisle: 100)],
            ground: 0x315736, concrete: 0xcdcac5, seats: 0x2c4063, wall: 0x406c46, surround: 0x57784d, shirts: [0x88a7cb, 0x406c46, 0xc7c9cb]
        ),
        // Rod Laver Arena: an oval.
        .ao: StadiumLook(
            Pit(height: 390, corner: 195), [Tier(rows: 4, aisle: 76), Tier(rows: 2, aisle: 100)],
            ground: 0x255b44, concrete: 0xa2a9b2, seats: 0x07345b, wall: 0x337056, surround: 0x2b5884, shirts: [0x70aadd, 0x337056, 0xc3cad1]
        ),
        // Centre Court: twelve sides, a small tier under a big one.
        .wimbledon: StadiumLook(
            Pit(height: 390, corner: 165, facets: 2), [Tier(rows: 2, aisle: 70), Tier(rows: 4, aisle: 84)],
            ground: 0x102e1a, concrete: 0xaab49c, seats: 0x325523, wall: 0x1f412a, surround: 0x547b45, shirts: [0x89ae7b, 0x6b4d9e, 0xb8a2d8]
        ),
        // An octagon.
        .indianwells: StadiumLook(
            Pit(height: 400, corner: 200, facets: 1), [Tier(rows: 2, aisle: 52), Tier(rows: 4, aisle: 88)],
            ground: 0x264c39, concrete: 0xafa9b4, seats: 0x403561, wall: 0x35604a, surround: 0x63588a, shirts: [0x86a6da, 0x35604a, 0xc6c9d0]
        ),
        // The court's own square bowl, inside the big round one of the football stadium.
        .miami: StadiumLook(
            Pit(height: 390, corner: 1), [Tier(rows: 2, aisle: 76, corner: 1), Tier(rows: 2, aisle: 92, corner: 3), Tier(rows: 2, aisle: 92, corner: 4)],
            ground: 0x255b54, concrete: 0xa4b3af, seats: 0x115158, wall: 0x337068, surround: 0x38777e, shirts: [0x7aa9d8, 0x337068, 0xc4c9cf]
        ),
        // Square, a tier less on the sea side.
        .montecarlo: StadiumLook(
            Pit(height: 390, corner: 0, facets: 0),
            [Tier(rows: 2, aisle: 80), Tier(rows: 2, aisle: 80), Tier(rows: 2, aisle: 92, sides: [.top, .right, .left])],
            ground: 0x143358, concrete: 0xcda99a, seats: 0x803717, wall: 0x224671, surround: 0xac5b3a, shirts: [0xdf9273, 0x224671, 0xdcc4b7]
        ),
        // Square, many narrow blocks.
        .madrid: StadiumLook(
            Pit(height: 400, corner: 0, facets: 0), [Tier(rows: 3, aisle: 62), Tier(rows: 3, aisle: 62)],
            ground: 0x621d3d, concrete: 0xd0a89a, seats: 0x853317, wall: 0x7c2c50, surround: 0xb2573a, shirts: [0xe68f73, 0x7c2c50, 0xdec4b7]
        ),
        // One single steep tier.
        .rome: StadiumLook(
            Pit(height: 390, corner: 60, facets: 1), [Tier(rows: 7, aisle: 84)],
            ground: 0x1e3c2c, concrete: 0xcbaa9b, seats: 0x7c3a1c, wall: 0x2d503d, surround: 0xa75e3e, shirts: [0xda9476, 0x2d503d, 0xdac5b7]
        ),
        // Toronto: a deep, almost round bowl, with a crown of separate stands on top. They are a little shorter than on the
        // website, where they touch on a phone.
        .canada: StadiumLook(
            Pit(height: 430, corner: 210, facets: 3), [Tier(rows: 4, aisle: 74), Tier(rows: 2, aisle: 200, apart: true, ends: -4)],
            ground: 0x7a1626, concrete: 0xc9c4c6, seats: 0x0d2141, wall: 0x356246, surround: 0x2c4368, shirts: [0x82a7da, 0xc23a4b, 0xc6c9d0]
        ),
        // The top tier only on the two long sides.
        .cincinnati: StadiumLook(
            Pit(height: 390, corner: 70), [Tier(rows: 2, aisle: 70), Tier(rows: 2, aisle: 80), Tier(rows: 2, aisle: 92, sides: [.left, .right], ends: 35)],
            ground: 0x2e5c35, concrete: 0xa9b4a0, seats: 0x2b5430, wall: 0x3d7144, surround: 0x4d7a52, shirts: [0x84a7d6, 0x3d7144, 0xc6c9ce]
        ),
        // Almost round, three thin tiers.
        .shanghai: StadiumLook(
            Pit(height: 466, corner: 233), [Tier(rows: 2, aisle: 64), Tier(rows: 2, aisle: 78), Tier(rows: 2, aisle: 92)],
            ground: 0x265743, concrete: 0xa7a1a9, seats: 0x271847, wall: 0x346c55, surround: 0x48396f, shirts: [0xad9ade, 0x346c55, 0xcec6d1]
        ),
        // Open at one end.
        .paris: StadiumLook(
            Pit(height: 390, corner: 150), [Tier(rows: 2, aisle: 84), Tier(rows: 4, aisle: 84, sides: [.left, .topLeft, .top, .topRight, .right])],
            ground: 0x10141f, concrete: 0x7c8498, seats: 0x02040c, wall: 0x2b3a5c, surround: 0x1a1f2b, shirts: [0x727f97, 0x3c4d73, 0xc4c2be]
        ),
    ]
}

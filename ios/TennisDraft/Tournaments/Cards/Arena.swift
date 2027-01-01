import SwiftUI

/// The stadium of a tournament, seen from above: its colours, the shape of its floor, its stands and its roof. Every
/// tournament has its own: those we know are in `known`, the others follow a rule that always gives them the same.
/// (The shapes are ours, not surveys. The database does not say the surface: it comes from the table.)
/// The Grand Slams and the Masters 1000 show their real stadium instead: `photo`; the others a ready-made picture, when there is one: `flat`.
nonisolated struct Arena: Hashable {
    enum Roof { case none, ring, sides }

    let court: Theme.ID
    let pit: StadiumLook.Pit
    let tiers: [StadiumLook.Tier]
    var roof = Roof.none
    /// Its pictures from straight above, for the ATP 500 and ATP 250 that have them.
    var flat: ArenaFlat?

    /// Its real stadium in 3D, for the courts that have one.
    var photo: ArenaPhoto? { ArenaPhoto.all[court] }
    var isDrawn: Bool { photo == nil && flat == nil }

    /// Its lights: down when I am out of the tournament, or when it is over. A photo is darker than a drawing, it loses less.
    func light(dark: Bool, drawn: Double) -> Color { Color(white: !dark ? 1 : photo == nil ? drawn : 0.7) }

    /// The same for every stadium: with more rows, it is a bigger one.
    static let scale = 0.86
    /// The size of the court, 1 when it fills its bowl: there is real ground around it.
    static let courtSize = 0.7

    /// From its centre to its outer edge, upright, in the points of `Bowl`.
    var half: CGSize {
        let walk = tiers.count > 2 ? 9.0 : 14
        let depth = 13 + tiers.reduce(0) { $0 + Double($1.rows) * 8.8 + 3 } + walk * Double(tiers.count - 1) + Bowl.rim
        return CGSize(width: 117 + depth * Self.scale, height: 248 + depth * Self.scale)
    }
}

/// The pictures of a real stadium: under its floodlights, and only its crowd, standing up, for the wave. Its measures are for a
/// stadium 1 wide; `all` has them, and ios/scripts/stadiums.py writes it.
nonisolated struct ArenaPhoto: Hashable {
    let height: Double
    /// Halfway up its walls and roofs, from the top: spires do not count.
    let middle: Double
    /// The centre of its court, from its top left corner.
    let court: CGPoint
    /// The whole picture, air included.
    let picture: CGRect
}

/// The pictures of a stadium seen from straight above, shown as they are. In metres, from the middle of the large one; `all` has them,
/// and ios/scripts/flats.py writes it.
nonisolated struct ArenaFlat: Hashable {
    /// The turn of each picture, in degrees.
    static let large = 82.0, row = 108.0

    /// The name of its files.
    let key: String
    /// What the eye sees of the large one, on each side of its middle.
    let half: CGSize
    /// The whole pictures, air included.
    let large, row: CGRect
    /// What the eye sees of the one of the rows.
    let seen: CGRect
}

// MARK: - Which one

extension Arena {
    private typealias Tier = StadiumLook.Tier

    init(_ tournament: Tournament) {
        let name = tournament.name.lowercased(), theme = tournament.theme.flatMap(Theme.ID.init)
        if let themed = theme.flatMap({ Self.themed[$0] }) { self = themed; return }
        let known = Self.known.first { name.contains($0.key) }
        self = known?.arena ?? .other(name, tournament.category)
        flat = known.flatMap { ArenaFlat.all[$0.key.replacing(" ", with: "-")] }
    }

    /// Not in the table: a hard court, and stands that depend only on its name.
    private static func other(_ name: String, _ category: Category) -> Arena {
        var luck = name.replacing(/\s+20\d\d$/, with: "").utf8.reduce(7) { ($0 * 31 + Int($1)) % 99_991 }
        func pick<T>(_ options: [T]) -> T { defer { luck = luck / options.count + 17 }; return options[luck % options.count] }
        let small = category == .atp250
        return Arena(
            court: pick([.hardTeal, .hardGreen, .hardNavy, .hardViolet, .hardSlate]),
            pit: pick([square, octagon, twelve, soft, round, oval]),
            tiers: small ? [Tier(rows: pick([3, 4, 5]), aisle: pick([58, 76, 96]))] : [Tier(rows: pick([2, 3]), aisle: 74), Tier(rows: pick([3, 4]), aisle: 90)],
            roof: pick([.none, .ring, .sides])
        )
    }

    private static let square = StadiumLook.Pit(height: 390, corner: 0, facets: 0), cut = StadiumLook.Pit(height: 390, corner: 60, facets: 1)
    private static let octagon = StadiumLook.Pit(height: 400, corner: 190, facets: 1), twelve = StadiumLook.Pit(height: 390, corner: 165, facets: 2)
    private static let soft = StadiumLook.Pit(height: 390, corner: 50), round = StadiumLook.Pit(height: 390, corner: 105), oval = StadiumLook.Pit(height: 390, corner: 195)

    private static let ends: Set<StadiumLook.Side> = [.top, .bottom], long: Set<StadiumLook.Side> = [.left, .right]
    /// Open at the far end; at the near end.
    private static let horseshoe: Set<StadiumLook.Side> = [.bottomLeft, .left, .topLeft, .top, .topRight, .right, .bottomRight]
    private static let cup: Set<StadiumLook.Side> = [.topLeft, .left, .bottomLeft, .bottom, .bottomRight, .right, .topRight]

    /// The Grand Slams and the Masters 1000: the shapes of `StadiumLook`, with all their rows.
    private static let themed: [Theme.ID: Arena] = [
        .clay: Arena(court: .clay, pit: .init(height: 380, corner: 84), tiers: [Tier(rows: 4, aisle: 92, corner: 3), Tier(rows: 5, aisle: 92, corner: 3)], roof: .sides),
        .usopen: Arena(court: .usopen, pit: .init(height: 390, corner: 120, facets: 1), tiers: [Tier(rows: 3, aisle: 70), Tier(rows: 3, aisle: 84), Tier(rows: 4, aisle: 100)]),
        .ao: Arena(court: .ao, pit: .init(height: 390, corner: 195), tiers: [Tier(rows: 5, aisle: 76), Tier(rows: 4, aisle: 100)], roof: .ring),
        .wimbledon: Arena(court: .wimbledon, pit: .init(height: 390, corner: 165, facets: 2), tiers: [Tier(rows: 3, aisle: 70), Tier(rows: 6, aisle: 84)], roof: .ring),
        .indianwells: Arena(court: .indianwells, pit: .init(height: 400, corner: 200, facets: 1), tiers: [Tier(rows: 3, aisle: 52), Tier(rows: 5, aisle: 88)]),
        .miami: Arena(court: .miami, pit: .init(height: 390, corner: 1), tiers: [Tier(rows: 2, aisle: 76, corner: 1), Tier(rows: 3, aisle: 92, corner: 3), Tier(rows: 3, aisle: 92, corner: 4)], roof: .sides),
        .montecarlo: Arena(court: .montecarlo, pit: square, tiers: [Tier(rows: 3, aisle: 80), Tier(rows: 2, aisle: 80), Tier(rows: 2, aisle: 92, sides: [.top, .right, .left])]),
        .madrid: Arena(court: .madrid, pit: .init(height: 400, corner: 0, facets: 0), tiers: [Tier(rows: 4, aisle: 62), Tier(rows: 4, aisle: 62)], roof: .ring),
        .rome: Arena(court: .rome, pit: .init(height: 390, corner: 60, facets: 1), tiers: [Tier(rows: 9, aisle: 84)]),
        .canada: Arena(court: .canada, pit: .init(height: 430, corner: 210, facets: 3), tiers: [Tier(rows: 6, aisle: 74), Tier(rows: 2, aisle: 200, apart: true, ends: -4)]),
        .cincinnati: Arena(court: .cincinnati, pit: .init(height: 390, corner: 70), tiers: [Tier(rows: 3, aisle: 70), Tier(rows: 3, aisle: 80), Tier(rows: 2, aisle: 92, sides: long, ends: 35)]),
        .shanghai: Arena(court: .shanghai, pit: .init(height: 466, corner: 233), tiers: [Tier(rows: 3, aisle: 64), Tier(rows: 2, aisle: 78), Tier(rows: 3, aisle: 92)], roof: .ring),
        .paris: Arena(court: .paris, pit: .init(height: 390, corner: 150), tiers: [Tier(rows: 3, aisle: 84), Tier(rows: 5, aisle: 84, sides: horseshoe)]),
    ]

    /// By a word of its name.
    private static let known: [(key: String, arena: Arena)] = [
        // Hard courts, in the open.
        ("brisbane", Arena(court: .hardTeal, pit: octagon, tiers: [Tier(rows: 4, aisle: 70)], roof: .ring)),
        ("hong kong", Arena(court: .hardGreen, pit: round, tiers: [Tier(rows: 3, aisle: 60), Tier(rows: 2, aisle: 80, sides: long)])),
        ("asb classic", Arena(court: .hardNavy, pit: square, tiers: [Tier(rows: 4, aisle: 90, apart: true, ends: 4)])),
        ("adelaide", Arena(court: .hardSlate, pit: oval, tiers: [Tier(rows: 5, aisle: 64)], roof: .sides)),
        ("delray", Arena(court: .hardGreen, pit: square, tiers: [Tier(rows: 4, aisle: 60, sides: horseshoe, ends: 6)])),
        ("qatar", Arena(court: .hardViolet, pit: twelve, tiers: [Tier(rows: 3, aisle: 70), Tier(rows: 3, aisle: 90)])),
        ("mexicano", Arena(court: .hardTeal, pit: soft, tiers: [Tier(rows: 3, aisle: 60), Tier(rows: 4, aisle: 100)], roof: .sides)),
        ("dubai", Arena(court: .hardGreen, pit: oval, tiers: [Tier(rows: 3, aisle: 56), Tier(rows: 3, aisle: 80)])),
        ("los cabos", Arena(court: .hardTeal, pit: cut, tiers: [Tier(rows: 4, aisle: 90, sides: cup, ends: 6)])),
        ("dc open", Arena(court: .hardNavy, pit: octagon, tiers: [Tier(rows: 3, aisle: 70), Tier(rows: 3, aisle: 80, sides: horseshoe)])),
        ("winston", Arena(court: .hardGreen, pit: soft, tiers: [Tier(rows: 3, aisle: 90), Tier(rows: 2, aisle: 90, sides: ends, ends: 10)])),
        ("chengdu", Arena(court: .hardViolet, pit: round, tiers: [Tier(rows: 5, aisle: 60)], roof: .ring)),
        ("hangzhou", Arena(court: .hardTeal, pit: oval, tiers: [Tier(rows: 3, aisle: 120, apart: true, ends: 0)])),
        ("china open", Arena(court: .hardViolet, pit: oval, tiers: [Tier(rows: 4, aisle: 60), Tier(rows: 3, aisle: 90)], roof: .ring)),
        ("japan", Arena(court: .hardGreen, pit: square, tiers: [Tier(rows: 3, aisle: 70), Tier(rows: 4, aisle: 70)], roof: .sides)),
        // Hard courts, in a hall.
        ("occitanie", Arena(court: .hardSlate, pit: soft, tiers: [Tier(rows: 4, aisle: 80), Tier(rows: 1, aisle: 80)], roof: .ring)),
        ("abn amro", Arena(court: .hardNavy, pit: round, tiers: [Tier(rows: 3, aisle: 70), Tier(rows: 4, aisle: 90)], roof: .ring)),
        ("dallas", Arena(court: .hardNavy, pit: twelve, tiers: [Tier(rows: 3, aisle: 80), Tier(rows: 3, aisle: 80)], roof: .sides)),
        ("almaty", Arena(court: .hardTeal, pit: twelve, tiers: [Tier(rows: 5, aisle: 84)], roof: .ring)),
        ("auvergne", Arena(court: .hardViolet, pit: cut, tiers: [Tier(rows: 3, aisle: 70), Tier(rows: 2, aisle: 90, sides: long)], roof: .none)),
        ("stockholm", Arena(court: .hardGreen, pit: square, tiers: [Tier(rows: 5, aisle: 100, sides: long, ends: 8)], roof: .sides)),
        ("basel", Arena(court: .hardNavy, pit: oval, tiers: [Tier(rows: 3, aisle: 80), Tier(rows: 3, aisle: 80)], roof: .ring)),
        ("erste bank", Arena(court: .hardSlate, pit: soft, tiers: [Tier(rows: 2, aisle: 80), Tier(rows: 5, aisle: 100)], roof: .ring)),
        ("european open", Arena(court: .hardTeal, pit: round, tiers: [Tier(rows: 3, aisle: 90), Tier(rows: 2, aisle: 90, sides: horseshoe)])),
        // Clay.
        ("argentina", Arena(court: .clayOpen, pit: cut, tiers: [Tier(rows: 5, aisle: 70)])),
        ("rio open", Arena(court: .clayOpen, pit: octagon, tiers: [Tier(rows: 3, aisle: 70), Tier(rows: 3, aisle: 84)])),
        ("chile", Arena(court: .clayOpen, pit: soft, tiers: [Tier(rows: 4, aisle: 76, sides: horseshoe, ends: 6)])),
        ("clay court", Arena(court: .clayOpen, pit: twelve, tiers: [Tier(rows: 4, aisle: 70)], roof: .sides)),
        ("hassan", Arena(court: .clayOpen, pit: square, tiers: [Tier(rows: 3, aisle: 60), Tier(rows: 2, aisle: 60, sides: long)])),
        ("tiriac", Arena(court: .clayOpen, pit: round, tiers: [Tier(rows: 4, aisle: 100, apart: true, ends: 0)])),
        ("barcelona", Arena(court: .clayOpen, pit: square, tiers: [Tier(rows: 3, aisle: 70), Tier(rows: 4, aisle: 84, sides: horseshoe)])),
        ("bmw", Arena(court: .clayOpen, pit: soft, tiers: [Tier(rows: 3, aisle: 60), Tier(rows: 3, aisle: 90)], roof: .sides)),
        ("geneva", Arena(court: .clayOpen, pit: octagon, tiers: [Tier(rows: 3, aisle: 70, sides: cup, ends: 6)])),
        ("hamburg", Arena(court: .clayOpen, pit: round, tiers: [Tier(rows: 3, aisle: 70), Tier(rows: 4, aisle: 90)], roof: .ring)),
        ("nordea", Arena(court: .clayOpen, pit: oval, tiers: [Tier(rows: 4, aisle: 60, sides: horseshoe, ends: 0)])),
        ("umag", Arena(court: .clayOpen, pit: twelve, tiers: [Tier(rows: 5, aisle: 84)])),
        ("gstaad", Arena(court: .clayOpen, pit: square, tiers: [Tier(rows: 5, aisle: 80, apart: true, ends: 4)])),
        ("estoril", Arena(court: .clayOpen, pit: soft, tiers: [Tier(rows: 3, aisle: 80), Tier(rows: 2, aisle: 80, sides: ends, ends: 14)])),
        ("kitzb", Arena(court: .clayOpen, pit: octagon, tiers: [Tier(rows: 4, aisle: 90, sides: horseshoe, ends: 0)], roof: .none)),
        // Grass.
        ("libema", Arena(court: .grassOpen, pit: soft, tiers: [Tier(rows: 3, aisle: 80, sides: cup, ends: 6)])),
        ("boss open", Arena(court: .grassOpen, pit: octagon, tiers: [Tier(rows: 4, aisle: 74)])),
        ("queen", Arena(court: .grassOpen, pit: square, tiers: [Tier(rows: 3, aisle: 70), Tier(rows: 4, aisle: 100, apart: true, ends: 8)])),
        ("terra wortmann", Arena(court: .grassOpen, pit: round, tiers: [Tier(rows: 3, aisle: 70), Tier(rows: 3, aisle: 84)], roof: .ring)),
        ("eastbourne", Arena(court: .grassOpen, pit: square, tiers: [Tier(rows: 4, aisle: 70, sides: horseshoe, ends: 6)])),
        ("mallorca", Arena(court: .grassOpen, pit: twelve, tiers: [Tier(rows: 4, aisle: 90, apart: true, ends: 0)])),
    ]
}

extension Tournament {
    /// The court its card and its page wear.
    var court: Theme { Theme[Arena(self).court] }
}

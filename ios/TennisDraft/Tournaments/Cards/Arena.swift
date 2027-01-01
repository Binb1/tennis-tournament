import SwiftUI

/// The stadium of a tournament: its court, and its pictures. The Grand Slams and the Masters 1000 have their real one in 3D (`photo`),
/// the ATP 500 and ATP 250 one seen from straight above (`flat`).
nonisolated struct Arena: Hashable {
    /// The colours of its card and of its page.
    let court: Theme.ID
    var flat: ArenaFlat?

    var photo: ArenaPhoto? { flat == nil ? ArenaPhoto.all[court] : nil }

    /// Its lights: down when I am out of the tournament, or when it is over. A photo at night is darker, it loses less.
    func light(_ mood: ArenaMood) -> Color { Color(white: !mood.dark ? 1 : photo != nil && mood.night ? 0.7 : 0.58) }

    /// Its whole picture, air included, from the centre of the stadium, in its own units.
    func box(_ degrees: Double) -> CGRect { photo?.picture ?? (degrees == ArenaFlat.row ? flat?.row : flat?.large) ?? .zero }
}

/// The pictures of a real stadium, under its floodlights and by day, shown as they are. Its measures are for a stadium 1 wide; `all` has
/// them, and ios/scripts/stadiums.py writes it.
nonisolated struct ArenaPhoto: Hashable {
    let height: Double
    /// Halfway up its walls and roofs, from the top: spires do not count.
    let middle: Double
    /// The whole picture, air included, from the centre of the stadium.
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
    init(_ tournament: Tournament) {
        if let theme = tournament.theme.flatMap(Theme.ID.init), ArenaPhoto.all[theme] != nil { self.init(court: theme); return }
        let name = tournament.name.lowercased()
        // Not in the table: a plain hard court.
        let (court, key) = Self.known.first { name.contains($0.key) } ?? (.hardGreen, "stockholm")
        self.init(court: court, flat: ArenaFlat.all[key.replacing(" ", with: "-")]!)
    }

    /// The court of each tournament, by a word of its name. The database does not say the surface.
    private static let known = ([
        .hardTeal: ["brisbane", "mexicano", "los cabos", "hangzhou", "almaty", "european open"],
        .hardGreen: ["hong kong", "delray", "dubai", "winston", "japan", "stockholm"],
        .hardNavy: ["asb classic", "dc open", "abn amro", "dallas", "basel"],
        .hardViolet: ["qatar", "chengdu", "china open", "auvergne"],
        .hardSlate: ["adelaide", "occitanie", "erste bank"],
        .clayOpen: ["argentina", "rio open", "chile", "clay court", "hassan", "tiriac", "barcelona", "bmw", "geneva", "hamburg", "nordea", "umag", "gstaad", "estoril", "kitzb"],
        .grassOpen: ["libema", "boss open", "queen", "terra wortmann", "eastbourne", "mallorca"],
    ] as KeyValuePairs<Theme.ID, [String]>).flatMap { court, keys in keys.map { (court: court, key: $0) } }
}

extension Tournament {
    /// The court its card and its page wear.
    var court: Theme { Theme[Arena(self).court] }
}

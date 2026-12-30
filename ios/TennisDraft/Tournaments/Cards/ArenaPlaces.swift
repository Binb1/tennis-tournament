#if DEBUG
import SwiftUI

/// Where the arena of a tournament lies, on each kind of card and at the top of its page.
extension ArenaPlace {
    enum Size {
        /// In the list.
        case regular
        /// The next pick, with its countdown.
        case hero
        /// The big one of the Live tab.
        case live
    }

    /// How far the arena goes over the top edge of the card.
    var over: CGFloat { fromMiddle ? 34 : 14 }
    /// Where the words start when the arena is above them.
    var wordsBelow: CGFloat { y + reach.height + 4 }

    static func of(_ tournament: Tournament, _ size: Size) -> ArenaPlace {
        if size == .live { return live(tournament) }
        let slam = tournament.category == .grandSlam
        // Over the words, in the middle: a Grand Slam, and the next pick.
        if slam || size == .hero { return middle(Arena(tournament), length: slam ? 236 : 224) }
        // Beside them: its length says how big the tournament is. They all lie the same way, as seen from the same plane.
        let arena = Arena(tournament), length = tournament.category == .masters1000 ? 122.0 : tournament.category == .atp500 ? 110 : 99
        let points = length / 2 / arena.half.height, reach = reach(arena, points, 108)
        return ArenaPlace(arena: arena, points: points, degrees: 108, x: reach.width + 5, y: reach.height - 14)
    }

    /// As wide as the card, whatever the tournament.
    static func live(_ tournament: Tournament) -> ArenaPlace { middle(Arena(tournament), length: 344) }

    /// At the top of the page, in the units of a card: whole, under the status bar.
    static func page(_ tournament: Tournament) -> ArenaPlace {
        var place = middle(Arena(tournament), length: 216)
        place.y = 56 + place.reach.height
        return place
    }

    private static func middle(_ arena: Arena, length: Double) -> ArenaPlace {
        let points = length / 2 / arena.half.height
        return ArenaPlace(arena: arena, points: points, degrees: 82, x: 0, y: reach(arena, points, 82).height - 34, fromMiddle: true)
    }
}

/// The Live tab's big card: the whole stadium whatever the tournament, over its words.
struct ArenaLiveCard<Name: View, Standing: View>: View {
    let tournament: Tournament
    let over: Bool
    @ViewBuilder let name: Name
    @ViewBuilder let standing: Standing
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme

    var body: some View {
        let place = ArenaPlace.live(tournament), light = Color(white: over ? 0.56 : 1)
        VStack(alignment: .leading, spacing: 3) {
            Color.clear.frame(height: place.wordsBelow - Space.card)
            name
            Spacer(minLength: 14)
            standing
        }
        .padding(Space.card)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background {
            ZStack {
                StadiumSurface(light: light)
                ArenaView(place: place, full: true, lively: true).colorMultiply(light)
            }
        }
        .padding(.top, place.over)
        .foregroundStyle(.white)
        .multilineTextAlignment(.leading)
        .contentShape(.card)
    }
}

/// The arena as the small picture of a row.
struct ArenaEmblem: View {
    let tournament: Tournament
    var dark = false

    var body: some View {
        let arena = Arena(tournament), degrees = 72.0, reach = ArenaPlace.reach(arena, 1, degrees)
        ArenaView(place: ArenaPlace(arena: arena, points: 0.098, degrees: degrees, x: 0, y: reach.height * 0.098, fromMiddle: true))
            .colorMultiply(Color(white: dark ? 0.62 : 1))
            .frame(width: 62, height: 2 * reach.height * 0.098)
    }
}
#endif

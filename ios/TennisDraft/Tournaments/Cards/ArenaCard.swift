#if DEBUG
import SwiftUI

/// A tournament as its stadium: the ground around it is the card, in the colour of its court.
struct ArenaCard: View {
    enum Size {
        /// In the list.
        case regular
        /// Far ahead, or over: lower, and no chips.
        case slim
        /// The next pick, with its countdown.
        case hero
        /// The big one of the Live tab.
        case live
    }

    let variant: CardVariant
    let facts: CardFacts
    var size = Size.regular
    @State private var mood: ArenaMood
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cardPressed) private var pressed

    init(variant: CardVariant, facts: CardFacts, size: Size) {
        self.variant = variant
        self.facts = facts
        self.size = size
        _mood = State(initialValue: ArenaMood.seen(facts.tournament.id) ?? facts.mood)
    }

    var body: some View {
        // With very large text, a stadium beside the words has no room; one above them stays.
        let place = ArenaPlace.of(facts.tournament, variant, size), big = typeSize.isAccessibilitySize && !place.fromMiddle
        words(place, big: big)
            .padding(Space.card)
            .frame(maxWidth: .infinity, minHeight: big ? 0 : minHeight(place), alignment: .topLeading)
            .background { ground(big ? nil : place) }
            .padding(.top, big ? 0 : place.over)
            .foregroundStyle(.white)
            .multilineTextAlignment(.leading)
            .contentShape(.card)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: facts.spoken))
            // What changed since the last look happens in front of the eyes.
            .onScrollVisibilityChange(threshold: 0.6) { if $0 { look() } }
            .onChange(of: facts.mood) { look() }
    }

    private func look() {
        if mood != facts.mood { withAnimation(.easeInOut(duration: 1.6).delay(0.4)) { mood = facts.mood } }
        facts.mood.remember(facts.tournament.id)
    }

    /// The lights go down on the card and its arena together; never on the words.
    @ViewBuilder private func ground(_ place: ArenaPlace?) -> some View {
        let light = Color(white: mood.dark ? 0.56 : 1)
        ZStack(alignment: .top) {
            theme.court(scheme).colorMultiply(light)
                .overlay {
                    if let place, place.cut { ArenaView(place: place, full: mood.full, lively: facts.isLive && !facts.isOver).colorMultiply(light) }
                }
                .clipShape(.card)
                .glassEdge()
            if let place, !place.cut {
                ArenaView(place: place, full: mood.full, lively: facts.isLive && !facts.isOver).colorMultiply(light)
                    .scaleEffect(pressed ? 1.05 : 1, anchor: place.fromMiddle ? .center : .trailing)
            }
        }
    }

    private func minHeight(_ place: ArenaPlace) -> CGFloat {
        let least: CGFloat = size == .slim ? 92 : facts.status == nil ? 116 : 152
        // A whole stadium stays over its card at the bottom.
        return place.cut || place.fromMiddle ? least : max(least, place.y + place.reach.height + 8)
    }

    // MARK: The words

    @ViewBuilder private func words(_ place: ArenaPlace, big: Bool) -> some View {
        let wide = big || place.fromMiddle || place.wordsBelow > 0
        VStack(alignment: .leading, spacing: 3) {
            if !big, place.wordsBelow > 0 { Color.clear.frame(height: place.wordsBelow - Space.card) }
            CardName(facts.name, size == .slim ? 24 : facts.isSlam || size == .hero ? 38 : 28)
                .frame(maxWidth: wide ? .infinity : place.wordsWidth, alignment: .leading)
            Text(facts.datedPlace).font(.subheadline.weight(.medium)).lineLimit(big ? nil : 1).minimumScaleFactor(0.85)
                .frame(maxWidth: wide ? .infinity : place.wordsWidth, alignment: .leading)
            if case .toPick(let round) = facts.moment, size == .hero {
                countdown(round)
            } else if facts.status != nil {
                if size == .slim {
                    Text([facts.player, facts.status].compactMap { $0 }.joined(separator: " · ")).font(.subheadline.weight(.semibold))
                        .frame(maxWidth: wide ? .infinity : place.wordsWidth, alignment: .leading)
                } else {
                    Spacer(minLength: 12)
                    CardChips(facts: facts, short: !wide)
                        .frame(maxWidth: wide ? .infinity : place.wordsWidth + (place.cut ? 14 : 44), alignment: .leading)
                }
            }
        }
    }

    @ViewBuilder private func countdown(_ round: Round) -> some View {
        let left = facts.leftInTwo(round)
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(left.big).font(.display(92, relativeTo: .largeTitle))
            Text(left.small).font(.display(38, relativeTo: .title))
        }
        .rolling(left.big + left.small, down: true)
        .lineLimit(1).minimumScaleFactor(0.5)
        .padding(.top, 2)
        Text("\(String(localized: .pickPlayer)) · \(roundName(round.name))")
            .font(.headline).foregroundStyle(.ballInk)
            .padding(.horizontal, 18).padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(.ball, in: .rect(cornerRadius: 26, style: .continuous))
    }
}

extension ArenaPlace {
    /// How far the arena goes over the top edge of the card.
    var over: CGFloat { cut ? 0 : fromMiddle ? 34 : 14 }
    /// Where the words start when the arena is above them; 0 when it is beside them.
    var wordsBelow: CGFloat { fromMiddle ? y + reach.height + 4 : 0 }
    var wordsWidth: CGFloat { cut ? 214 : 338 + Space.card - 2 * reach.width - 4 }

    static func of(_ tournament: Tournament, _ variant: CardVariant, _ size: ArenaCard.Size) -> ArenaPlace {
        if size == .live { return live(tournament, variant) }
        let arena = Arena(tournament), slam = tournament.category == .grandSlam
        let luck = tournament.shortName.utf8.reduce(0) { ($0 * 31 + Int($1)) % 9973 }
        if variant == .s1 {
            if slam {
                // Its lower part, down to the same line for all four.
                let points = 162 / arena.half.height
                return ArenaPlace(arena: arena, points: points, degrees: 84, x: 0, y: 152 - reach(arena, points, 84).height, fromMiddle: true, cut: true)
            }
            let points = 0.52, degrees = [78.0, 102, 66][luck % 3]
            // The end of the stadium is always as far in the card.
            return ArenaPlace(arena: arena, points: points, degrees: degrees, x: 132 - reach(arena, points, degrees).width, y: size == .slim ? 50 : 64, cut: true)
        }
        if variant.isClean {
            if slam || size == .hero {
                let points = (slam ? 118.0 : 112) / arena.half.height, reach = reach(arena, points, 82)
                return ArenaPlace(arena: arena, points: points, degrees: 82, x: 0, y: reach.height - 34, fromMiddle: true)
            }
            let length = tournament.category == .masters1000 ? 122.0 : tournament.category == .atp500 ? 110 : 99
            let points = length / 2 / arena.half.height, reach = reach(arena, points, 108)
            return ArenaPlace(arena: arena, points: points, degrees: 108, x: reach.width + 5, y: reach.height - 14)
        }
        // Whole: its length says how big the tournament is. They all lie the same way, as seen from the same plane.
        let length: Double = switch tournament.category {
        case .grandSlam: size == .hero ? 290 : 250
        case .masters1000: size == .hero ? 270 : 168
        case .atp500: size == .hero ? 256 : 152
        case .atp250: size == .hero ? 244 : 136
        }
        let points = length / 2 / arena.half.height
        // Over the words, in the middle: a Grand Slam, and the next pick.
        if slam || size == .hero {
            let reach = reach(arena, points, 82)
            return ArenaPlace(arena: arena, points: points, degrees: 82, x: 0, y: reach.height - 34, fromMiddle: true)
        }
        // The end near the words is the high one: the chips have the room under it.
        let reach = reach(arena, points, 108)
        return ArenaPlace(arena: arena, points: points, degrees: 108, x: reach.width - 6, y: reach.height - 14)
    }
}

/// The Live tab's big card: the whole stadium whatever the tournament, over its words.
struct ArenaLiveCard<Name: View, Standing: View>: View {
    let tournament: Tournament
    let variant: CardVariant
    let over: Bool
    @ViewBuilder let name: Name
    @ViewBuilder let standing: Standing
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme

    var body: some View {
        let place = ArenaPlace.live(tournament, variant), light = Color(white: over ? 0.56 : 1)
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
                if variant.isClean {
                    StadiumSurface(variant: variant, light: light)
                } else {
                    theme.court(scheme).colorMultiply(light)
                        .overlay { if place.cut { ArenaView(place: place, full: true, lively: true).colorMultiply(light) } }
                        .clipShape(.card).glassEdge()
                }
                if !place.cut { ArenaView(place: place, full: true, lively: true).colorMultiply(light) }
            }
        }
        .padding(.top, place.over)
        .foregroundStyle(.white)
        .multilineTextAlignment(.leading)
        .contentShape(.card)
    }
}

extension ArenaPlace {
    /// At the top of the page, in the units of a card: under the status bar, whole; or its end alone.
    static func page(_ tournament: Tournament, _ variant: CardVariant) -> ArenaPlace {
        let top = 56.0, card = of(tournament, variant, .regular)
        if variant == .s1, !card.fromMiddle {
            let points = card.points * 0.62, reach = reach(card.arena, points, card.degrees)
            return ArenaPlace(arena: card.arena, points: points, degrees: card.degrees, x: 100 - reach.width, y: top + reach.height, cut: true)
        }
        let points = 108 / card.arena.half.height
        return ArenaPlace(arena: card.arena, points: points, degrees: 82, x: 0, y: top + reach(card.arena, points, 82).height, fromMiddle: true)
    }

    static func live(_ tournament: Tournament, _ variant: CardVariant) -> ArenaPlace {
        let arena = Arena(tournament), points = 172 / arena.half.height // as wide as the card, whatever the tournament
        if variant == .s1 { return ArenaPlace(arena: arena, points: points * 1.1, degrees: 84, x: 0, y: 72, fromMiddle: true, cut: true) }
        return ArenaPlace(arena: arena, points: points, degrees: 82, x: 0, y: reach(arena, points, 82).height - 34, fromMiddle: true)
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

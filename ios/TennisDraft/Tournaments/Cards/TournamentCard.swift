import SwiftUI

/// A tournament as a card of its court's colour, with its whole stadium lying on it. On the left one figure, then
/// the name and one line, always at the same place; the stadium is on the right, or over the words when it is large.
struct TournamentCard: View {
    private let facts: CardFacts
    /// The next pick: a large card, with its countdown.
    private let hero: Bool
    @State private var mood: ArenaMood
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cardPressed) private var pressed

    /// `toPick`: the round I still have to pick for.
    init(tournament: Tournament, list: TournamentList, now: Date, toPick: Round? = nil, hero: Bool = false) {
        facts = CardFacts(tournament, list: list, now: now, toPick: toPick)
        self.hero = hero
        _mood = State(initialValue: ArenaMood.seen(tournament.id) ?? facts.mood)
    }

    var body: some View {
        let place = ArenaPlace.of(facts.tournament, hero ? .hero : .regular)
        // With very large text, a stadium beside the words has no room; one above them stays.
        let big = typeSize.isAccessibilitySize, shown = !big || place.fromMiddle
        content(place)
            .frame(maxWidth: .infinity, minHeight: shown && !place.fromMiddle ? max(84, place.y + place.reach.height + 9) : 0, alignment: place.fromMiddle ? .topLeading : .leading)
            .background {
                CardSurface(shape: .card, light: light)
                    .overlay(alignment: .top) {
                        if shown {
                            ArenaView(place: place, full: mood.full)
                                .colorMultiply(light)
                                .scaleEffect(pressed ? 1.04 : 1, anchor: place.fromMiddle ? .center : .trailing)
                        }
                    }
            }
            .padding(.top, shown ? place.over : 0)
            .foregroundStyle(.white)
            .multilineTextAlignment(.leading)
            .contentShape(.card)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: facts.spoken))
            // What changed since the last look happens in front of the eyes.
            .onScrollVisibilityChange(threshold: 0.6) { if $0 { look() } }
            .onChange(of: facts.mood) { look() }
            .environment(\.theme, facts.tournament.court)
    }

    /// The lights of the card and of its stadium; never those of the words.
    private var light: Color { Color(white: mood.dark ? 0.56 : 1) }

    private func look() {
        if mood != facts.mood { withAnimation(.easeInOut(duration: 1.6).delay(0.4)) { mood = facts.mood } }
        facts.mood.remember(facts.tournament.id)
    }

    @ViewBuilder private func content(_ place: ArenaPlace) -> some View {
        if place.fromMiddle {
            VStack(alignment: .leading, spacing: 0) {
                Color.clear.frame(height: place.wordsBelow + 6)
                words(place).padding(.horizontal, Space.card).padding(.bottom, Space.card)
            }
        } else {
            words(place)
                .padding(.vertical, 13)
                .padding(.leading, 14)
                .padding(.trailing, typeSize.isAccessibilitySize ? 14 : place.x + place.reach.width + 8)
        }
    }

    // MARK: The words

    @ViewBuilder private func words(_ place: ArenaPlace) -> some View {
        if hero, case .toPick(let round) = facts.moment {
            VStack(alignment: .leading, spacing: 0) {
                CardTitle(name: facts.name, size: 40)
                line("\(facts.category) · \(roundName(round.name))", flag: true).padding(.top, 1)
                countdown(round).padding(.top, 6).padding(.bottom, 8)
                Text(.pickPlayer)
                    .font(.headline).foregroundStyle(.ballInk)
                    .padding(.horizontal, 18).padding(.vertical, 10)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(.ball, in: .rect(cornerRadius: 25, style: .continuous))
            }
        } else {
            AdaptiveStack(spacing: 12) {
                CardFigure(facts: facts)
                VStack(alignment: .leading, spacing: 1) {
                    CardTitle(name: facts.name, size: place.fromMiddle ? 34 : 25)
                    if facts.status == nil { line(facts.category, flag: true) } else { state }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func line(_ words: String, flag: Bool) -> some View {
        Text([flag ? facts.tournament.flag : nil, words].compactMap { $0 }.joined(separator: "  "))
            .font(.subheadline.weight(.semibold)).lineLimit(typeSize.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.8)
    }

    /// My player and where he is; or what to do, in yellow.
    private var state: some View {
        HStack(spacing: 7) {
            if case .inPlay = facts.moment { LiveDot() } else if case .live = facts.moment { LiveDot() }
            if typeSize.isAccessibilitySize {
                Text(facts.line).fixedSize(horizontal: false, vertical: true)
            } else {
                ViewThatFits(in: .horizontal) {
                    Text(facts.line)
                    Text(facts.shortLine)
                    Text(facts.shortestLine).minimumScaleFactor(0.75)
                }
                .lineLimit(1)
            }
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(facts.isToDo ? .ball : .white)
    }

    private func countdown(_ round: Round) -> some View {
        let left = leftInTwo(round.locksAt.timeIntervalSince(facts.now))
        return HStack(alignment: .firstTextBaseline, spacing: 9) {
            Text(left.big).font(.display(88, relativeTo: .largeTitle)).rolling(left.big, down: true)
            Text(left.small).font(.display(38, relativeTo: .title)).rolling(left.small, down: true)
        }
        .lineLimit(1).minimumScaleFactor(0.5)
        .padding(.vertical, -9) // the font's own air
    }
}

/// The one figure of a card: the day it starts, the round where I am, or the time left to pick. Always plain.
private struct CardFigure: View {
    let facts: CardFacts
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let (big, small) = facts.figure, large = typeSize.isAccessibilitySize
        let layout = large ? AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8)) : AnyLayout(VStackLayout(spacing: -3))
        layout {
            Text(big).font(.display(small == nil ? 27 : 32, relativeTo: .title)).lineLimit(1).minimumScaleFactor(0.6)
            if let small { Text(small).font(.text(13, relativeTo: .footnote).weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7) }
        }
        .rolling(big, down: true)
        .textCase(.uppercase)
        .frame(minWidth: large ? 0 : 46, minHeight: large ? 0 : 54)
    }
}

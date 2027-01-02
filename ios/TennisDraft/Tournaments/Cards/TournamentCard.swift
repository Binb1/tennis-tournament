import SwiftUI

/// A tournament as a card of its court's colour, with its whole stadium lying on it. On the left one figure, then
/// the name and one line, always at the same place; the stadium is on the right, or over the words when it is large.
struct TournamentCard: View {
    private let facts: CardFacts
    /// Any but `regular` is a large card: what there is to do, or what comes next, with the time left in big figures.
    private let size: ArenaPlace.Size
    @State private var mood: ArenaMood
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cardPressed) private var pressed
    @Environment(\.displayScale) private var scale

    /// `toPick`: the round I still have to pick for.
    init(tournament: Tournament, list: TournamentList, now: Date, toPick: Round? = nil, size: ArenaPlace.Size = .regular) {
        facts = CardFacts(tournament, list: list, now: now, toPick: toPick)
        self.size = size
        _mood = State(initialValue: ArenaMood.seen(tournament.id) ?? facts.mood)
    }

    var body: some View {
        let place = ArenaPlace.of(facts.tournament, size)
        // With very large text, a stadium beside the words has no room; one above them stays.
        let big = typeSize.isAccessibilitySize, shown = !big || place.fromMiddle
        content(place)
            .frame(maxWidth: .infinity, minHeight: place.fromMiddle ? 0 : ArenaPlace.cardHeight, alignment: place.fromMiddle ? .topLeading : .leading)
            // The lights of the card and of its stadium go down; never those of the words.
            .background {
                CardSurface(shape: .card, light: Color(white: mood.dark ? 0.56 : 1))
                    .overlay(alignment: .top) {
                        if shown {
                            ArenaView(place: place, mood: mood)
                                .scaleEffect(pressed ? 1.04 : 1, anchor: place.fromMiddle ? .center : .trailing)
                        }
                    }
            }
            .padding(.top, place.over)
            .foregroundStyle(.white)
            .multilineTextAlignment(.leading)
            .contentShape(.card)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: facts.spoken))
            // What changed since the last look happens in front of the eyes.
            .onScrollVisibilityChange(threshold: 0.6) { if $0 { look() } }
            .onChange(of: facts.mood) { look() }
            // The picture of its page is made under the finger, to be there when the page opens.
            .onChange(of: pressed) {
                guard pressed else { return }
                let large = ArenaPicture(.page(facts.tournament).grown(ArenaScene.grow(UIScreen.main.bounds.width)), night: facts.mood.night, scale: scale)
                Task { await ArenaPictures.image(large) }
            }
            .environment(\.theme, facts.tournament.court)
    }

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
        } else if size == .first {
            words(place).padding(Space.card)
        } else {
            words(place)
                .padding(.vertical, 6)
                .padding(.leading, 14)
                .padding(.trailing, typeSize.isAccessibilitySize ? 14 : ArenaPlace.wordsRight)
        }
    }

    // MARK: The words

    @ViewBuilder private func words(_ place: ArenaPlace) -> some View {
        if size != .regular {
            big(beside: !place.fromMiddle)
        } else {
            AdaptiveStack(spacing: 12) {
                CardFigure(facts: facts)
                VStack(alignment: .leading, spacing: 2) {
                    CardTitle(name: facts.name, size: place.fromMiddle ? 34 : 25)
                    line
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// One line: "On now", what there is to do, or the category; then my player, or when it starts.
    private var line: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 6))
        let roomy = typeSize.isAccessibilitySize || facts.tournament.category == .grandSlam
        return layout {
            if facts.isLive, !facts.mood.dark { OnNow() }
            if let toDo = facts.toDo { YellowMark(words: toDo) }
            // A small card has no room for the three.
            if facts.player == nil, facts.toDo == nil || roomy { CategoryChip(tournament: facts.tournament) }
            if typeSize.isAccessibilitySize {
                if let line = facts.lines.first { line.fixedSize(horizontal: false, vertical: true) }
            } else {
                ViewThatFits(in: .horizontal) {
                    ForEach(Array(facts.lines.enumerated()), id: \.offset) { $1 }
                    if facts.toDo != nil {
                        // Its day is already on the left: smaller, or nothing, rather than half a word.
                        facts.lines.last?.font(.footnote.weight(.semibold))
                        Color.clear.frame(width: 0, height: 0)
                    } else if let last = facts.lines.last {
                        last.minimumScaleFactor(0.75)
                    }
                }
                .lineLimit(1)
            }
        }
        .font(.subheadline.weight(.semibold))
    }

    // MARK: Large

    /// `beside`: the stadium is at the right of the time left, and the name takes one line, for it to be always at the same place.
    @ViewBuilder private func big(beside: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 5) {
                if beside {
                    Text(facts.name).font(.display(40, relativeTo: .title)).textCase(.uppercase).lineLimit(1).minimumScaleFactor(0.5)
                } else {
                    CardTitle(name: facts.name, size: 40)
                }
                AdaptiveStack(spacing: 8) {
                    CategoryChip(tournament: facts.tournament)
                    Text(what).font(.subheadline.weight(.semibold)).lineLimit(typeSize.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.8)
                }
            }
            .frame(height: beside ? ArenaPlace.besideTop : nil, alignment: .top)
            if beside {
                time(stacked: true)
                    .frame(maxWidth: .infinity, minHeight: ArenaPlace.besideHeight, alignment: .leading)
                    .padding(.trailing, ArenaPlace.besideRight - Space.card)
            } else {
                time(stacked: false)
            }
            if case .toPick = facts.moment { button(.pickPlayer, picks: true) } else if !facts.joined { button(.tournamentsJoin, picks: false) }
        }
    }

    /// The time left to pick, else before it starts.
    @ViewBuilder private func time(stacked: Bool) -> some View {
        if case .toPick(let round) = facts.moment {
            let left = timeToPick(round.locksAt.timeIntervalSince(facts.now))
            figure(left.big, left.small, stacked: stacked).padding(.top, stacked ? 0 : 8)
        } else if let start = facts.when.map(startWords) {
            VStack(alignment: .leading, spacing: 0) {
                Text(start.lead).font(.headline).padding(.top, stacked ? 0 : 12)
                // "Tomorrow", without a figure, is long.
                if stacked, start.small.isEmpty { CardName(start.big, 42) } else { figure(start.big, start.small) }
            }
        }
    }

    /// The round to pick for; else the day it starts, and whether I am in.
    private var what: String {
        if case .toPick(let round) = facts.moment { return roundName(round.name) }
        let day = facts.tournament.startsAt?.formatted(.dateTime.weekday(.wide).day().month(.wide)).firstCapitalized
        return [facts.joined ? String(localized: .tournamentsStateJoined) : nil, day].compactMap { $0 }.joined(separator: " · ")
    }

    private func figure(_ big: String, _ small: String, stacked: Bool = false) -> some View {
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: -17)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 9))
        return layout {
            Text(big).font(.display(88, relativeTo: .largeTitle)).rolling(big, down: true).layoutPriority(1).flush(big, 88)
            Text(small).font(.display(stacked ? 34 : 38, relativeTo: .title)).rolling(small, down: true)
        }
        .textCase(.uppercase)
        .lineLimit(1).minimumScaleFactor(0.5)
        .padding(.vertical, -9) // the font's own air
    }

    /// Straight to the players, or to the page where I join.
    private func button(_ title: LocalizedStringResource, picks: Bool) -> some View {
        NavigationLink(value: OpenedTournament(tournament: facts.tournament, card: size, mood: facts.mood, picks: picks)) { Text(title) }
            .buttonStyle(.primary)
            .padding(.top, 14)
    }

    /// "Starts in 4 days" in three parts: "Starts in", "4", "days"; "Starts tomorrow" in two.
    private func startWords(_ when: String) -> (lead: String, big: String, small: String) {
        let whole = String(localized: .tournamentsStarts(when: when))
        guard let number = whole.firstMatch(of: /\d+/) else {
            return (whole.replacing(when, with: "").trimmingCharacters(in: .whitespaces), when, "")
        }
        return (whole[..<number.range.lowerBound].trimmingCharacters(in: .whitespaces), String(number.output), whole[number.range.upperBound...].trimmingCharacters(in: .whitespaces))
    }
}

/// The card of a tournament, which opens its page.
struct TournamentLink: View {
    let tournament: Tournament
    let list: TournamentList
    let now: Date
    var toPick: Round?
    var size = ArenaPlace.Size.regular
    let zoom: Namespace.ID

    var body: some View {
        CardLink(opened: OpenedTournament(tournament: tournament, card: size, mood: list.mood(of: tournament)), zoom: zoom) {
            TournamentCard(tournament: tournament, list: list, now: now, toPick: toPick, size: size)
        }
        .onCourtRow()
    }
}

/// The one figure of a card: the day it starts, or the round where I am. Always plain.
struct CardFigure: View {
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

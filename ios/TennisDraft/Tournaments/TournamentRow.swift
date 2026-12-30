import SwiftUI

extension Tournament {
    /// "🇫🇷 Roland-Garros 2026".
    var title: String { [flag, name].compactMap { $0 }.joined(separator: " ") }

    /// Picks are open during registration (round 1 only) and live.
    func canPick(_ round: Round?) -> Round? {
        guard let round, status == .live || round.idx == 1 else { return nil }
        return round
    }
}

extension Tournament {
    /// Its own court; nil is the player's.
    var court: Theme? {
        #if DEBUG
        if CardVariant.current != nil { return arenaCourt }
        #endif
        return theme.flatMap(Theme.ID.init).map { Theme[$0] }
    }

    /// Without its year, for the big titles: the date is always beside it.
    var shortName: String { name.replacing(/\s+20\d\d$/, with: "") }

    /// "29 December · Masters 1000".
    var dates: String {
        let day = startsAt?.formatted(.dateTime.day().month(.wide)) ?? String(localized: .commonDateTbd)
        return "\(day) · \(test ? String(localized: .tournamentsTest) : category.label)"
    }
}

extension TournamentList {
    /// Where I am in a tournament: "Round 2 · Jannik Sinner", or the pick that is missing. nil when there is nothing to say.
    func myLine(in tournament: Tournament, now: Date) -> String? {
        guard let me = mine[tournament.id] else { return nil }
        let last = lastPicks[me.entryID]
        if picksKnown, me.alive, tournament.hasDraw, let open = tournament.canPick(openRound[tournament.id]), open.locksAt > now,
           last?.picked.contains(open.id) != true {
            return String(localized: .tournamentsNoPickYet(round: roundName(open.name)))
        }
        if picksKnown, !me.alive, last?.roundIdx != me.eliminatedRound { return String(localized: .tournamentsNoPickAtLock) }
        return last.map { "\(roundName($0.roundName)) · \($0.player)" }
    }

    /// How it ended for me; nil while I am in.
    func myEnd(in tournament: Tournament) -> String? {
        guard let me = mine[tournament.id] else { return nil }
        if !me.alive { return String(localized: .tournamentsStateOut) }
        return tournament.status == .finished ? String(localized: .tournamentsStateWinner) : nil
    }
}

/// A tournament of the moment: a card painted with its court, with what to do or where I am on a chip.
struct TournamentCard: View {
    let tournament: Tournament
    let list: TournamentList
    let now: Date
    /// The round I still have to pick for.
    var toPick: Round?
    /// The first card of the list, when there is something to do in it.
    var prominent = false
    /// Far ahead, or over.
    var slim = false
    @Environment(\.theme) private var playerTheme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        #if DEBUG
        if let variant = CardVariant.current {
            let hero = variant.hasHero && prominent && toPick != nil
            let facts = CardFacts(tournament, list: list, now: now, toPick: toPick)
            Group {
                if variant.isClean { StadiumCard(variant: variant, facts: facts, hero: hero) } else { ArenaCard(variant: variant, facts: facts, size: hero ? .hero : slim ? .slim : .regular) }
            }
            .environment(\.theme, tournament.court ?? playerTheme)
        } else {
            card
        }
        #else
        card
        #endif
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(tournament.shortName)
                .font(.display(28, relativeTo: .title))
                .textCase(.uppercase)
                .lineSpacing(-4)
                .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : 232, alignment: .leading) // beside the lines
                .fixedSize(horizontal: false, vertical: true)
            Text([tournament.flag, tournament.dates].compactMap { $0 }.joined(separator: "  ")).font(.subheadline.weight(.medium))
            if hasChips {
                Spacer(minLength: 20)
                AdaptiveStack(spacing: 8) { chips }
            }
        }
        .foregroundStyle(.white)
        .multilineTextAlignment(.leading)
        .padding(Space.card)
        .frame(maxWidth: .infinity, minHeight: hasChips ? 150 : 96, alignment: .topLeading)
        .background { CourtPrint(crop: .card(piece)) }
        .clipShape(.card)
        .glassEdge()
        .livePulse(tournament.status == .live)
        .environment(\.theme, tournament.court ?? playerTheme)
        .contentShape(.card)
        .accessibilityElement(children: .combine)
    }

    /// The piece of court on the card, always the same for a tournament.
    private var piece: Int { tournament.id.uuidString.utf8.reduce(0) { ($0 * 31 + Int($1)) % 9973 } }

    /// Before its draw is out, there is nothing more to say than its date.
    private var hasChips: Bool { tournament.status == .live || tournament.hasDraw }

    @ViewBuilder private var chips: some View {
        if let toPick {
            Text(.pickPlayer).chip(tint: .ball)
            let left = formatLeft(toPick.locksAt.timeIntervalSince(now))
            ViewThatFits(in: .horizontal) { // the time left matters more than the round
                Text("\(roundName(toPick.name)) · \(left)")
                Text(left)
            }
            .rolling(left, down: true)
            .chip()
        } else if let line = list.myLine(in: tournament, now: now) {
            HStack(spacing: 7) {
                if tournament.status == .live, list.myEnd(in: tournament) == nil { LiveDot() }
                Text([list.myEnd(in: tournament), line].compactMap { $0 }.joined(separator: " · "))
            }
            .chip()
        } else if tournament.status == .live {
            HStack(spacing: 7) { LiveDot(); Text(.commonStatusLive) }.chip()
        } else if tournament.status == .registration, list.mine[tournament.id] == nil {
            Text(.tournamentJoin).chip(tint: .ball)
        } else {
            Text(tournament.statusLabel).chip()
        }
    }
}

/// A tournament in a list: its court, its name, one line (my pick, else when and which category), and how it ended for me.
struct TournamentRow: View {
    let tournament: Tournament
    let list: TournamentList
    let now: Date
    /// My points in it, on the profile.
    var points: Int?
    @Environment(\.theme) private var playerTheme

    var body: some View {
        NavigationLink(value: tournament) {
            HStack(spacing: Space.item) {
                picture
                RowLabel(title: tournament.name, subtitle: list.myLine(in: tournament, now: now) ?? tournament.dates, value: value)
            }
        }
    }

    @ViewBuilder private var picture: some View {
        #if DEBUG
        if CardVariant.current != nil { ArenaEmblem(tournament: tournament, dark: CardFacts(tournament, list: list, now: now).isOver) } else { print }
        #else
        print
        #endif
    }

    private var print: some View {
        CourtPrint(crop: .thumbnail)
            .frame(width: 42, height: 42)
            .clipShape(.rect(cornerRadius: 11, style: .continuous))
            .glassEdge(.rect(cornerRadius: 11, style: .continuous))
            .environment(\.theme, tournament.court ?? playerTheme)
    }

    /// How it ended for me, then my points when shown.
    private var value: String? {
        let parts = [list.myEnd(in: tournament), points.map { String(localized: .stakePts(n: String($0))) }].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

extension View {
    /// The card that opens its tournament's page.
    @ViewBuilder func zoomSource(_ id: UUID, in space: Namespace.ID) -> some View {
        #if DEBUG
        // Cutting it to the card would cut the stadium that goes over its edge.
        if let variant = CardVariant.current, variant != .s1 { matchedTransitionSource(id: id, in: space) } else { matchedTransitionSource(id: id, in: space) { $0.clipShape(.card) } }
        #else
        matchedTransitionSource(id: id, in: space) { $0.clipShape(.card) }
        #endif
    }

    /// Which card opens the page: the stadium at its top starts from the one of the card.
    /// `over`: the lights are down there for me.
    @ViewBuilder func openedFrom(live: Bool = false, hero: Bool = false, over: Bool) -> some View {
        #if DEBUG
        environment(\.openedFrom, live ? .live : hero && CardVariant.current?.hasHero == true ? .hero : .regular).environment(\.openedOver, over)
        #else
        self
        #endif
    }

    @ViewBuilder func cardPress() -> some View {
        #if DEBUG
        if CardVariant.current != nil { buttonStyle(ArenaPressStyle()) } else { buttonStyle(.pressable) }
        #else
        buttonStyle(.pressable)
        #endif
    }
}

extension TournamentList {
    /// Nothing more to expect from it: I am out, or it is finished and I did not win it.
    func isOver(_ tournament: Tournament) -> Bool { mine[tournament.id].map { !$0.alive } ?? (tournament.status == .finished) }
}

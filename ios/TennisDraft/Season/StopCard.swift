import SwiftUI

/// The chosen stop of my season (src/components/season/StopCard.tsx): its stadium, my run there round after round, and what there is
/// to do. The same card as the big ones of the Tournaments tab, and it opens the same way.
struct StopCard: View {
    let stop: Stop
    let list: TournamentList
    let now: Date
    let zoom: Namespace.ID

    private var tournament: Tournament { stop.tournament }

    var body: some View {
        let mood = list.mood(of: tournament), place = ArenaPlace.of(tournament, .hero)
        CardLink(opened: OpenedTournament(tournament: tournament, card: .hero, mood: mood), zoom: zoom) {
            VStack(alignment: .leading, spacing: 0) {
                Color.clear.frame(height: place.wordsBelow + 6)
                words(mood).padding(.horizontal, Space.card).padding(.bottom, Space.card)
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .background {
                CardSurface(shape: .card).overlay(alignment: .top) { ArenaView(place: place, full: mood.full).colorMultiply(place.arena.light(dark: mood.dark)) }
            }
            .padding(.top, place.over)
            .foregroundStyle(.white)
            .multilineTextAlignment(.leading)
            .contentShape(.card)
        }
        .environment(\.theme, tournament.court)
    }

    private func words(_ mood: ArenaMood) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            CardTitle(name: tournament.shortName, size: 40).accessibilityAddTraits(.isHeader)
            AdaptiveStack(spacing: 8) {
                if stop.isOn { OnNow() }
                CategoryChip(tournament: tournament)
                if !stop.isOn { Text(tournament.startsAt?.formatted(.dateTime.day().month(.wide)) ?? String(localized: .commonDateTbd)).font(.subheadline.weight(.semibold)) }
            }
            .padding(.top, 5)
            RowDivider().padding(.vertical, Space.row)
            if let run = stop.run { rounds(run) } else { standing }
            action(mood)
        }
    }

    /// Joined or not, and what it is worth.
    private var standing: some View {
        let worth = tournament.category.maxPoints(rounds: Category.rounds(ofDraw: tournament.drawSize))
        let words = [Self.state(of: stop), tournament.status == .registration ? String(localized: .tourWorth(count: worth)) : nil]
        return Text(words.compactMap { $0 }.joined(separator: " · ")).font(.subheadline)
    }

    // MARK: My run

    @ViewBuilder private func rounds(_ run: Stop.Run) -> some View {
        VStack(spacing: 8) {
            ForEach(run.steps) { step in
                HStack(spacing: Space.header) {
                    Text(roundShort(step.round)).font(.display(20, relativeTo: .subheadline)).frame(minWidth: 38, alignment: .leading).accessibilityLabel(Text(roundName(step.round)))
                    if let flag = Flag.emoji(step.country) { Text(flag).accessibilityHidden(true) }
                    Text(step.player ?? String(localized: .tourNoPick)).fontWeight(.semibold).lineLimit(1).minimumScaleFactor(0.8)
                        .strikethrough(step.player != nil && step.result == .lost).frame(maxWidth: .infinity, alignment: .leading)
                    Text(result(step)).monospacedDigit().foregroundStyle(step.result == .won ? .white : .quiet)
                }
                .accessibilityElement(children: .combine)
            }
            if run.won { bonus(.pointsLastStandingTitle) }
            if run.champion { bonus(.pointsChampionTitle) }
        }
        .font(.subheadline)
        RowDivider().padding(.vertical, Space.row)
        HStack(alignment: .firstTextBaseline, spacing: Space.item) {
            Text(Self.state(of: stop)).font(.headline).frame(maxWidth: .infinity, alignment: .leading)
            Text("\(Text(run.points, format: .number).font(.display(40, relativeTo: .title))) \(Text(.seasonPts).font(.subheadline))")
        }
        .accessibilityElement(children: .combine)
    }

    private func result(_ step: Stop.Run.Step) -> String {
        switch step.result {
        case .won: step.points > 0 ? "+\(step.points)" : String(localized: .shellResultWon)
        case .lost: String(localized: .shellResultLost)
        case nil: String(localized: .tourOnCourt)
        }
    }

    private func bonus(_ title: LocalizedStringResource) -> some View {
        HStack {
            Text(title).fontWeight(.semibold).frame(maxWidth: .infinity, alignment: .leading)
            Text(verbatim: "+\(tournament.category.bonusPoints)").monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: What there is to do

    /// Straight to the players, or to the page where I join.
    @ViewBuilder private func action(_ mood: ArenaMood) -> some View {
        let round = list.roundToPick(in: tournament, now: now)
        if round != nil || list.canJoin(tournament) {
            NavigationLink(value: OpenedTournament(tournament: tournament, card: .hero, mood: mood, picks: round != nil)) { Text(round != nil ? .pickPlayer : .tournamentsJoin) }
                .buttonStyle(.primary)
                .padding(.top, 14)
        }
        if let round {
            Text(verbatim: "\(String(localized: .tournamentsLeftToPick(left: formatLeft(round.locksAt.timeIntervalSince(now))))) · \(roundName(round.name))")
                .font(.footnote).frame(maxWidth: .infinity).multilineTextAlignment(.center).padding(.top, 8)
        }
    }

    /// Where I stand in it: "Joined", "Out · Quarter-finals".
    static func state(of stop: Stop) -> String {
        guard let entry = stop.entry else { return String(localized: stop.isOn && stop.tournament.lateJoin ? .tournamentsLateJoinOpen : .tournamentsNotJoined) }
        if stop.tournament.status == .registration { return String(localized: .tournamentsStateJoined) }
        if entry.alive { return String(localized: stop.isOver ? .tournamentsStateWinner : .tournamentsStateAlive) }
        guard let last = stop.run?.steps.last, last.player != nil else { return String(localized: .tournamentsNoPickAtLock) }
        return "\(String(localized: .tournamentsStateOut)) · \(roundName(last.round))"
    }
}

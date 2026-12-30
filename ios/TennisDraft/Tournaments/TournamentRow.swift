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

/// A tournament in a row of the profile: its stadium, its name, one line (my pick, else when and which category), and how it ended for me.
struct TournamentRow: View {
    let tournament: Tournament
    let list: TournamentList
    let now: Date
    /// My points in it.
    var points: Int?

    var body: some View {
        let mood = list.mood(of: tournament)
        NavigationLink(value: OpenedTournament(tournament: tournament, mood: mood)) {
            HStack(spacing: Space.item) {
                ArenaEmblem(tournament: tournament, dark: mood.dark)
                RowLabel(title: tournament.name, subtitle: list.myLine(in: tournament, now: now) ?? tournament.dates, value: value)
            }
        }
    }

    /// How it ended for me, then my points when shown.
    private var value: String? {
        let parts = [list.myEnd(in: tournament), points.map { String(localized: .stakePts(n: String($0))) }].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

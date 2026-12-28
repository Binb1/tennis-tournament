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

/// A tournament in a list: its name, one line (my pick, else when and which category), and how it ended for me.
struct TournamentRow: View {
    let tournament: Tournament
    let list: TournamentList
    let now: Date
    /// My points in it, on the profile.
    var points: Int?

    var body: some View {
        NavigationLink(value: tournament) {
            RowLabel(title: tournament.title, subtitle: subtitle, value: value)
        }
    }

    /// How it ended for me, then my points when shown.
    private var value: String? {
        let parts = [state, points.map { String(localized: .stakePts(n: String($0))) }].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private var me: EntryStatus? { list.mine[tournament.id] }

    private var subtitle: String {
        guard let me else { return dates }
        let last = list.lastPicks[me.entryID]
        if list.picksKnown, me.alive, tournament.hasDraw, let open = tournament.canPick(list.openRound[tournament.id]), open.locksAt > now,
           last?.picked.contains(open.id) != true {
            return String(localized: .tournamentsNoPickYet(round: roundName(open.name)))
        }
        if list.picksKnown, !me.alive, last?.roundIdx != me.eliminatedRound { return String(localized: .tournamentsNoPickAtLock) }
        return last.map { "\(roundName($0.roundName)) · \($0.player)" } ?? dates
    }

    private var dates: String {
        let day = tournament.startsAt?.formatted(.dateTime.day().month(.wide)) ?? String(localized: .commonDateTbd)
        return "\(day) · \(tournament.test ? String(localized: .tournamentsTest) : tournament.category.label)"
    }

    /// How it ended for me. While I am in, the second line says it all.
    private var state: String? {
        guard let me else { return nil }
        if !me.alive { return String(localized: .tournamentsStateOut) }
        return tournament.status == .finished ? String(localized: .tournamentsStateWinner) : nil
    }
}

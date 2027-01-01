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
}

extension TournamentList {
    /// The round I still have to pick for. Before the draw is out there is nobody to pick yet.
    func roundToPick(in tournament: Tournament, now: Date) -> Round? {
        guard picksKnown, tournament.hasDraw, let me = mine[tournament.id], me.alive, let round = tournament.canPick(openRound[tournament.id]),
              round.locksAt > now, lastPicks[me.entryID]?.picked.contains(round.id) != true else { return nil }
        return round
    }
}

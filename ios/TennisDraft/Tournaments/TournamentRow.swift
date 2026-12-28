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

/// A tournament in a list: its name, one line (my pick, else when and which category), and where I stand.
struct TournamentRow: View {
    let tournament: Tournament
    let list: TournamentList
    let now: Date

    var body: some View {
        NavigationLink(value: tournament) {
            RowLabel(title: tournament.title, subtitle: subtitle, value: state)
        }
    }

    private var me: EntryStatus? { list.mine[tournament.id] }

    private var subtitle: String {
        guard let me else { return dates }
        let last = list.lastPicks[me.entryID]
        if me.alive, tournament.hasDraw, let open = tournament.canPick(list.openRound[tournament.id]), open.locksAt > now,
           last?.picked.contains(open.id) != true {
            return String(localized: .tournamentsNoPickYet(round: roundName(open.name)))
        }
        if !me.alive, last?.roundIdx != me.eliminatedRound { return String(localized: .tournamentsNoPickAtLock) }
        return last.map { "\(roundName($0.roundName)) · \($0.player)" } ?? dates
    }

    private var dates: String {
        let day = tournament.startsAt?.formatted(.dateTime.day().month(.wide)) ?? String(localized: .commonDateTbd)
        return "\(day) · \(tournament.test ? String(localized: .tournamentsTest) : tournament.category.label)"
    }

    private var state: String? {
        guard let me else {
            return tournament.status == .registration && !tournament.hasDraw ? nil : tournament.statusLabel
        }
        return switch tournament.status {
        case .registration, .draft: String(localized: .tournamentsStateJoined)
        case _ where !me.alive: String(localized: .tournamentsStateOut)
        case .finished: String(localized: .tournamentsStateWinner)
        case .live: String(localized: .tournamentsStateAlive)
        }
    }
}

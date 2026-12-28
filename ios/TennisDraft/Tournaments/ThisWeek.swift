import SwiftUI

/// The category ladder, lit up for what is played this week (live, or starting within 7 days): how many tournaments
/// per category and what each is worth, the others dimmed.
struct ThisWeek: View {
    let rows: [Tournament]
    let now: Date

    var body: some View {
        let week = rows.filter {
            !$0.test && ($0.status == .live
                || ($0.status == .registration && ($0.startsAt.map { $0.timeIntervalSince(now) < 7 * 24 * 3600 } ?? false)))
        }
        if !week.isEmpty {
            Section(String(localized: .tournamentsThisWeek)) {
                ForEach(Category.allCases.filter { c in week.contains { $0.category == c } }, id: \.self) { category in
                    let names = week.filter { $0.category == category }.map(\.name)
                    AdaptiveStack(spacing: 8) {
                        CategoryBadge(category: category)
                        Text(.tournamentsWeekCount(count: names.count))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(verbatim: "×\(category.multiplier)").bold()
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityHint(names.joined(separator: ", "))
                }
            }
        }
    }
}

/// What needs doing now, soonest lock first: rounds I still have to pick for. With nothing to pick,
/// the open tournaments I have not joined.
struct ToDo: View {
    let list: TournamentList
    let now: Date

    var body: some View {
        let picks = list.tournaments.compactMap { tournament -> (Tournament, Round, TimeInterval)? in
            guard let me = list.mine[tournament.id], me.alive,
                  let round = pickable(tournament, list.openRound[tournament.id]),
                  !(list.lastPicks[me.entryID]?.picked.contains(round.id) ?? false) else { return nil }
            let left = round.locksAt.timeIntervalSince(now)
            return left > 0 ? (tournament, round, left) : nil
        }
        .sorted { $0.2 < $1.2 }
        let joinable = picks.isEmpty
            ? list.tournaments.filter { $0.status == .registration && $0.hasDraw && list.mine[$0.id] == nil } : []
        if !picks.isEmpty || !joinable.isEmpty {
            Section(picks.isEmpty ? String(localized: .tournamentsJoinOpen) : String(localized: .tournamentsToDo)) {
                ForEach(picks, id: \.0.id) { tournament, round, left in
                    NavigationLink(value: tournament) {
                        HStack(alignment: .top, spacing: 12) {
                            ball
                            VStack(alignment: .leading) {
                                // Before the draw is out there is nobody to pick yet: no call to action.
                                let name = [tournament.flag, tournament.name].compactMap { $0 }.joined(separator: " ")
                                if tournament.hasDraw {
                                    Text(.tournamentsPickPlayer(round: roundName(round.name))).font(.headline)
                                    Text(.tournamentsLocksIn(name: name, left: formatLeft(left)))
                                        .font(.subheadline).foregroundStyle(.secondary)
                                } else {
                                    Text(name).font(.headline)
                                    Text("\(String(localized: .commonStatusNoDraw)) · \(String(localized: .tournamentsLocksIn(name: roundName(round.name), left: formatLeft(left))))")
                                        .font(.subheadline).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
                ForEach(joinable) { tournament in
                    NavigationLink(value: tournament) {
                        HStack(alignment: .top, spacing: 12) {
                            ball
                            Text(.tournamentsJoin(name: [tournament.flag, tournament.name].compactMap { $0 }.joined(separator: " "))).font(.headline)
                        }
                    }
                }
            }
        }
    }

    private var ball: some View {
        Image(systemName: "tennisball.fill").font(.system(size: 22)).foregroundStyle(Theme.ball)
    }
}

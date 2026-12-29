#if DEBUG
import SwiftUI

/// SAMPLES, made up on the phone and never sent anywhere: the states the live data does not have today.
enum CardSamples {
    private struct Sample {
        let name: String, theme: Theme.ID?, category: Category, country: String, start: String, draw: Int
        var status = TournamentStatus.live
        /// My latest pick: its round (from 1), the player, the result.
        var pick: (idx: Int, player: String, result: String?)?
        var joined = true
        var out = false
        /// Until the next lock.
        var lock: TimeInterval?
        /// The round that locks next.
        var open = 1
    }

    private static let hour = 3600.0
    /// By page of `-cardStates`.
    private static let pages: [[(LocalizedStringResource, [Sample])]] = [
        [
            (.tournamentsToDo, [Sample(name: "Roland-Garros", theme: .clay, category: .grandSlam, country: "FRA", start: "2026-12-20", draw: 128, pick: (3, "Jannik Sinner", "won"), lock: 3.2 * hour, open: 4)]),
            (.tournamentsJoinOpen, [Sample(name: "Internationaux de Strasbourg", theme: .clay, category: .atp500, country: "FRA", start: "2026-12-31", draw: 32, status: .registration, joined: false, lock: 40 * hour)]),
        ],
        [
            (.commonStatusLive, [
                Sample(name: "Wimbledon", theme: .wimbledon, category: .grandSlam, country: "GBR", start: "2026-12-29", draw: 128, pick: (1, "Carlos Alcaraz", nil), lock: 5.4 * hour),
                Sample(name: "Monte-Carlo Masters", theme: .montecarlo, category: .masters1000, country: "MON", start: "2026-12-26", draw: 56, pick: (4, "Lorenzo Musetti", nil), lock: 20 * hour, open: 5),
            ]),
        ],
        [
            (.commonStatusLive, [
                Sample(name: "Queen's Club Championships", theme: .wimbledon, category: .atp500, country: "GBR", start: "2026-12-27", draw: 32, pick: (2, "Jack Draper", "won"), lock: 30 * hour, open: 3),
                Sample(name: "US Open", theme: .usopen, category: .grandSlam, country: "USA", start: "2026-12-15", draw: 128, pick: (5, "Ben Shelton", "lost"), out: true),
            ]),
        ],
        [
            (.commonStatusFinished, [
                Sample(name: "Swiss Open Gstaad", theme: .clay, category: .atp250, country: "SUI", start: "2026-07-13", draw: 32, status: .finished, pick: (5, "Casper Ruud", "won")),
                Sample(name: "Boss Open", theme: .wimbledon, category: .atp250, country: "GER", start: "2026-06-08", draw: 32, status: .finished, joined: false),
            ]),
        ],
    ]

    struct Shown {
        let title: LocalizedStringResource
        let tournaments: [Tournament]
    }

    static func page(_ number: Int, now: Date) -> (sections: [Shown], list: TournamentList, toPick: [Round]) {
        var mine: [UUID: EntryStatus] = [:], open: [UUID: Round] = [:], picks: [UUID: LastPick] = [:], toPick: [Round] = []
        let sections = pages[min(max(number, 1), pages.count) - 1].map { title, samples in
            Shown(title: title, tournaments: samples.map { sample in
                let isToDo = title.key == LocalizedStringResource.tournamentsToDo.key
                let id = UUID(), entry = UUID(), rounds = Int(log2(Double(sample.draw)).rounded(.up))
                func round(_ idx: Int, locks: Date = .distantPast) -> Round {
                    let name = [0: "Finale", 1: "Demies", 2: "Quarts", 3: "8es de finale"][rounds - idx] ?? (idx == 1 ? "1er tour" : "\(idx)e tour")
                    return Round(id: UUID(), tournamentID: id, idx: idx, name: name, locksAt: locks)
                }
                if let lock = sample.lock { open[id] = round(sample.open, locks: now + lock) }
                if sample.joined { mine[id] = EntryStatus(entryID: entry, tournamentID: id, alive: !sample.out, eliminatedRound: sample.out ? sample.pick?.idx : nil) }
                if let pick = sample.pick {
                    let round = pick.idx == sample.open && sample.lock != nil ? open[id]! : round(pick.idx)
                    picks[entry] = LastPick(roundID: round.id, roundIdx: pick.idx, roundName: round.name, player: pick.player, country: nil, result: pick.result, picked: isToDo ? [round.id] : Set([round.id, open[id]?.id].compactMap { $0 }))
                }
                if isToDo { toPick.append(open[id]!) }
                return Tournament(
                    id: id, name: sample.name, tour: "ATP", drawSize: sample.draw, status: sample.status,
                    startsAt: try? Date("\(sample.start)T12:00:00Z", strategy: .iso8601), theme: sample.theme?.rawValue, lateJoin: false, test: false,
                    category: sample.category, country: sample.country, players: [Count(count: sample.draw)]
                )
            })
        }
        return (sections, TournamentList(tournaments: sections.flatMap(\.tournaments), mine: mine, openRound: open, lastPicks: picks), toPick)
    }
}

/// A page of samples, in the place of the real list.
struct CardSamplesView: View {
    @State private var page = CardSamples.page(CardVariant.samplesPage, now: .now)

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            CourtList {
                ForEach(page.sections, id: \.title.key) { section in
                    Section {
                        ForEach(section.tournaments) { tournament in
                            let toPick = page.toPick.first { $0.tournamentID == tournament.id }
                            TournamentCard(tournament: tournament, list: page.list, now: context.date, toPick: toPick, prominent: toPick != nil)
                                .stacked(tournament.id != section.tournaments.last?.id && toPick == nil)
                                .onCourtRow()
                        }
                    } header: {
                        CourtHeader(section.title)
                    }
                }
            }
        }
        .pageTitle(.tournamentsTitle, large: true)
    }
}
#endif

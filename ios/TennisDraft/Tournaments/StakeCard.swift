import SwiftUI

/// What is at stake on a tournament: the most a player can score, and on tap the points per round.
struct StakeCard: View {
    let detail: TournamentDetail
    @State private var open = false

    var body: some View {
        let category = detail.tournament.category
        let lastIdx = detail.rounds.map(\.idx).max() ?? 0
        let lines = detail.rounds.map {
            (String(localized: .stakeRoundWon(round: roundName($0.name))), category.roundPoints(idx: $0.idx, lastIdx: lastIdx))
        } + [
            (String(localized: .stakeLastStanding), category.bonusPoints),
            (String(localized: .stakeGoodChampion), category.bonusPoints),
        ]
        Section {
            DisclosureGroup(isExpanded: $open) {
                ForEach(lines, id: \.0) { line in
                    LabeledContent(line.0) { Text(verbatim: "+\(line.1)").bold().monospacedDigit() }
                }
                Text(.stakeExplain).font(.footnote).foregroundStyle(.secondary)
                Link(destination: Backend.website.appending(path: "points")) { Text(.stakeScaleLink) }
                    .font(.footnote)
            } label: {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        AdaptiveStack(spacing: 8) {
                            CategoryBadge(category: category)
                            Text(.stakeAtStake(mult: String(category.multiplier))).font(.caption).foregroundStyle(.secondary)
                        }
                        Text(.stakeUpTo(max: String(category.maxPoints(rounds: detail.rounds.count)))).font(.title3.bold())
                    }
                    if detail.me != nil, detail.tournament.status != .registration {
                        Spacer()
                        VStack(alignment: .trailing, spacing: 4) {
                            Text(.stakeScored).font(.caption).foregroundStyle(.secondary)
                            Text(.stakePts(n: String(detail.myPoints))).font(.title3.bold()).monospacedDigit()
                        }
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

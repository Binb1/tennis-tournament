import SwiftUI

/// What the tournament is worth: my points and the most a player can score; on tap, the points per round.
struct StakeCard: View {
    let detail: TournamentDetail

    var body: some View {
        let category = detail.tournament.category
        let lastIdx = detail.rounds.map(\.idx).max() ?? 0
        Section {
            DisclosureGroup {
                ForEach(detail.rounds) { round in
                    line(.stakeRoundWon(round: roundName(round.name)), category.roundPoints(idx: round.idx, lastIdx: lastIdx))
                }
                line(.stakeLastStanding, category.bonusPoints)
                line(.stakeGoodChampion, category.bonusPoints)
            } label: {
                RowLabel(title: category.label, subtitle: points(category))
            }
        }
    }

    private func points(_ category: Category) -> String {
        let most = String(localized: .stakeUpTo(max: String(category.maxPoints(rounds: detail.rounds.count))))
        guard detail.me != nil, detail.tournament.status != .registration else { return most }
        return "\(String(localized: .stakeScored)) \(String(localized: .stakePts(n: String(detail.myPoints)))) · \(most)"
    }

    private func line(_ title: LocalizedStringResource, _ points: Int) -> some View {
        LabeledContent { Text(verbatim: "+\(points)").monospacedDigit() } label: { Text(title) }
    }
}

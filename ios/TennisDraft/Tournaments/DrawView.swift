import SwiftUI

/// "Official draw" tab: the matches of one round, and the way to the whole bracket.
struct DrawView: View {
    let detail: TournamentDetail
    @Binding var showBracket: Bool
    let zoom: Namespace.ID
    @State private var roundID: UUID?

    var body: some View {
        if detail.players.isEmpty || detail.rounds.isEmpty {
            Section { Text(.tournamentDrawNotPublished) }
        } else if detail.matches.isEmpty {
            Section { Text(.tournamentNoMatches) }
        } else {
            // At first, the round being played; the final once the tournament is over.
            let selected = detail.rounds.first { $0.id == roundID } ?? detail.roundInPlay ?? detail.rounds[detail.rounds.count - 1]
            Section {
                MenuRow(.drawRound, selection: Binding(get: { selected.id }, set: { roundID = $0 })) {
                    ForEach(detail.rounds) { Text(roundName($0.name)).tag($0.id) }
                }
            }
            Section { Button(.drawFull) { showBracket = true }.buttonStyle(.secondary).growsInto(BracketView.source, zoom).onCourtRow() }
            // A bye is not a match: the bracket shows them.
            let matches = detail.bracket(withMyPicks: false).joined().filter { $0.round.id == selected.id && $0.isKnown && !$0.isBye }
            Section {
                ForEach(matches) { MatchRow(match: $0) }
                if matches.isEmpty { Text(.tournamentNoQualified) }
            }
        }
    }
}

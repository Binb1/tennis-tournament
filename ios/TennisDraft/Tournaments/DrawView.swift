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
                GlassEffectContainer {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: Space.item) { controls(selected) }
                        VStack(spacing: Space.item) { controls(selected) }
                    }
                    .buttonStyle(.secondary)
                }
                .onCourtRow()
            }
            // A bye is not a match: the bracket shows them.
            let matches = detail.bracket(withMyPicks: false).joined().filter { $0.round.id == selected.id && $0.isKnown && !$0.isBye }
            Section {
                ForEach(matches) { MatchRow(match: $0) }
                if matches.isEmpty { Text(.tournamentNoQualified) }
            }
        }
    }

    @ViewBuilder private func controls(_ selected: Round) -> some View {
        Menu {
            Picker(selection: Binding(get: { selected.id }, set: { roundID = $0 })) {
                ForEach(detail.rounds) { Text(roundName($0.name)).tag($0.id) }
            } label: { Text(.drawRound) }.pickerStyle(.inline)
        } label: {
            HStack(spacing: 6) {
                Text(roundName(selected.name)).lineLimit(1)
                Image(systemName: "chevron.down").font(.caption2.weight(.bold)).accessibilityHidden(true)
            }
        }
        .buttonStyle(GlassButtonStyle(wide: false))
        .accessibilityHint(Text(.drawRound))
        Button { showBracket = true } label: { Text(.drawFull).lineLimit(1) }.growsInto(BracketView.source, zoom)
    }
}

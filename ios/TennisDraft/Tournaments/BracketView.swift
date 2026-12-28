import SwiftUI

/// The whole draw, full screen: one page per round, each with the matches it leads to. My picks are marked on it.
struct BracketView: View {
    let store: TournamentStore
    /// Opens on my pick of this round. Otherwise on the round being played (the quarter-finals once it is over).
    var pick: Round?
    @State private var roundID: UUID?
    /// How far down the draw the page is, from 0 to 1. The other pages follow, so a match leads to its next one.
    @State private var depth = 0.0
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        CourtStack(isSheet: true) {
            Group {
                if let detail = store.detail, !detail.matches.isEmpty {
                    VStack(spacing: 0) {
                        rounds(detail)
                        pages(detail)
                    }
                    .navigationTitle(roundName(detail.rounds.first { $0.id == roundID }?.name ?? ""))
                    .onAppear { open(detail) }
                } else {
                    CourtList { Section { Text(.tournamentNoMatches) } }
                }
            }
            .background(Court())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(role: .close) { dismiss() } }
            }
        }
        .trackScreen("bracket")
    }

    private func open(_ detail: TournamentDetail) {
        guard roundID == nil else { return }
        if let pick, let mine = detail.myPath[pick.id]?.first(where: { $0.value == detail.pick(in: pick)?.id }) {
            roundID = pick.id
            let count = 1 << ((detail.rounds.last?.idx ?? pick.idx) - pick.idx)
            depth = Double(mine.key - 1) / Double(max(1, count - 1))
        } else {
            roundID = (detail.roundInPlay ?? detail.rounds.suffix(3).first)?.id
        }
    }

    private func rounds(_ detail: TournamentDetail) -> some View {
        Picker(selection: Binding(get: { roundID }, set: { id in withAnimation { roundID = id } })) {
            ForEach(detail.rounds) { round in
                Text(typeSize.isAccessibilitySize ? roundName(round.name) : roundShort(round.name))
                    .accessibilityLabel(roundName(round.name))
                    .tag(Optional(round.id))
            }
        } label: {
            Text(.drawRound)
        }
        .segmentedOrMenu(typeSize)
        .controlSize(.large)
        .padding(.horizontal)
        .padding(.bottom, 8)
    }

    private func pages(_ detail: TournamentDetail) -> some View {
        let columns = detail.bracket(withMyPicks: true) + [[]] // nothing after the final
        return ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: 0) {
                ForEach(Array(detail.rounds.enumerated()), id: \.element.id) { index, round in
                    RoundPage(matches: columns[index], next: columns[index + 1], isCurrent: round.id == roundID, depth: $depth)
                        .containerRelativeFrame(.horizontal)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $roundID)
        .scrollIndicators(.hidden)
    }
}

/// The matches of a round, two by two, and beside each pair the match its winners play.
private struct RoundPage: View {
    let matches: [BracketMatch]
    let next: [BracketMatch]
    let isCurrent: Bool
    @Binding var depth: Double
    @State private var position = ScrollPosition()
    /// How far this page can scroll.
    @State private var range = 0.0
    @ScaledMetric(relativeTo: .subheadline) private var height = 84
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                if next.isEmpty {
                    ForEach(matches) { card($0, .card).frame(height: height) }
                } else {
                    ForEach(next) { pair($0) }
                }
            }
            .padding(.horizontal)
        }
        .scrollPosition($position)
        .onScrollGeometryChange(for: Double.self) { max(0, $0.contentSize.height - $0.containerSize.height) } action: { _, new in
            range = new
            if depth > 0 { position.scrollTo(y: depth * new) }
        }
        .onScrollPhaseChange { _, phase, context in
            if phase == .idle, isCurrent, range > 0 { depth = min(1, max(0, context.geometry.contentOffset.y / range)) }
        }
        .onChange(of: depth) { if !isCurrent { position.scrollTo(y: depth * range) } }
    }

    private func pair(_ match: BracketMatch) -> some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                ForEach(matches[2 * match.position - 2 ..< 2 * match.position]) { card($0, .card).frame(height: height) }
            }
            // At the accessibility text sizes there is only room for one round.
            if !typeSize.isAccessibilitySize {
                Links().stroke(.white.opacity(0.5), lineWidth: 1.5).frame(width: 16)
                card(match, .brief).containerRelativeFrame(.horizontal) { width, _ in width * 0.31 }
                    .accessibilityHidden(true) // read on its own page
            }
        }
        .frame(height: 2 * height)
    }

    /// The grey of the frosted cards, but flat: glass on a page of 96 would stutter. A match that is not known yet has only its outline.
    private func card(_ match: BracketMatch, _ size: MatchView.Size) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12)
        return MatchView(match: match, size: size)
            .padding(4)
            .background {
                shape.fill(Color(white: 0.16).opacity(0.5))
                if match.match == nil { shape.stroke(.white.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [4])) }
            }
    }
}

/// The lines from two matches to the one they lead to.
private nonisolated struct Links: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.height / 4))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.height / 4))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.height * 3 / 4))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.height * 3 / 4))
        path.move(to: CGPoint(x: rect.midX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

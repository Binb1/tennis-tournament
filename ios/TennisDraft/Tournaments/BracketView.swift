import SwiftUI

/// The whole draw, full screen: a round and the next one side by side, page by page. My picks are marked on it.
struct BracketView: View {
    let store: TournamentStore
    /// Opens on my pick of this round. Otherwise on the round being played (the quarter-finals once it is over).
    var pick: Round?
    /// The round on the left of the screen.
    @State private var roundID: UUID?
    /// How far down the draw the page is, from 0 to 1. The other pages follow, so a match leads to its next one.
    @State private var depth = 0.0
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    /// The button it opens from.
    static let source = "bracket"

    /// With large text there is only room for one round.
    private var span: Int { typeSize < .xxLarge ? 2 : 1 }

    var body: some View {
        CourtStack {
            Group {
                if let detail = store.detail, !detail.matches.isEmpty {
                    let pages = Array(detail.rounds.dropLast(span - 1)) // the final comes beside the semi-finals
                    VStack(spacing: 10) {
                        RoundStrip(rounds: detail.rounds, current: pages.firstIndex { $0.id == roundID } ?? 0, span: span) { index in
                            withAnimation(.move) { roundID = pages[min(max(index, 0), pages.count - 1)].id }
                        }
                        tree(pages, columns: detail.bracket(withMyPicks: true))
                    }
                    .onAppear { open(detail, pages) }
                    .onChange(of: span) { if !pages.contains(where: { $0.id == roundID }) { roundID = pages.last?.id } }
                } else {
                    CourtList { Section { Text(.tournamentNoMatches) } }
                }
            }
            .background(Court())
            .navigationTitle(store.tournament.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) { PageTitle(title: store.tournament.title) }
                ToolbarItem(placement: .cancellationAction) { Button(role: .close) { dismiss() } }
            }
        }
        .trackScreen("bracket")
    }

    private func open(_ detail: TournamentDetail, _ pages: [Round]) {
        guard roundID == nil else { return }
        let mine = pick.flatMap { pick in detail.myPath[pick.id]?.first { $0.value == detail.pick(in: pick)?.id }?.key }
        let round = mine == nil ? detail.roundInPlay ?? detail.rounds.suffix(3).first : pick
        roundID = (pages.first { $0.id == round?.id } ?? pages.last)?.id
        if let mine, let pick, let last = detail.rounds.last {
            depth = Double(mine - 1) / Double(max(1, 1 << (last.idx - pick.idx) - 1))
        }
    }

    private func tree(_ pages: [Round], columns: [[BracketMatch]]) -> some View {
        ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: 0) {
                ForEach(Array(pages.enumerated()), id: \.element.id) { index, round in
                    RoundPage(
                        matches: columns[index], next: span == 2 && index + 1 < columns.count ? columns[index + 1] : [],
                        isCurrent: round.id == roundID, depth: $depth
                    )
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
    /// Empty when the round is alone on the page.
    let next: [BracketMatch]
    let isCurrent: Bool
    @Binding var depth: Double
    @State private var position = ScrollPosition()
    /// How far this page can scroll.
    @State private var range = 0.0
    /// The room of a match, enough for the sets under each name at the accessibility text sizes.
    @ScaledMetric(relativeTo: .caption) private var slot = 104

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                if next.isEmpty {
                    ForEach(matches) { MatchCard(match: $0).frame(height: slot) }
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
                ForEach(matches[2 * match.position - 2 ..< 2 * match.position]) { MatchCard(match: $0).frame(height: slot) }
            }
            Links().stroke(.white.opacity(0.4), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)).frame(width: 24)
            MatchCard(match: match)
                .accessibilityHidden(matches.count > 2) // read on its own page; the final has none
        }
        .frame(height: 2 * slot)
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

/// The rounds, with a window over those on screen. Tap a round to go there; the arrows go one round at a time.
private struct RoundStrip: View {
    let rounds: [Round]
    let current: Int
    /// How many rounds are on screen.
    let span: Int
    let go: (Int) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            Picker(selection: Binding(get: { current }, set: { go($0) })) {
                ForEach(rounds.indices, id: \.self) { Text(roundName(rounds[$0].name)) }
            } label: {
                Text(.drawRound)
            }
            .tint(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal)
        } else {
            strip
        }
    }

    private var strip: some View {
        HStack(spacing: 0) {
            ForEach(Array(rounds.enumerated()), id: \.element.id) { index, round in
                Button { go(index) } label: {
                    VStack(spacing: 6) {
                        Text(roundShort(round.name))
                            .font(.caption2.weight((current..<current + span).contains(index) ? .heavy : .medium))
                            .foregroundStyle(.white)
                        glyph(index).frame(height: 34)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(roundName(round.name))
                .accessibilityAddTraits(index == current ? .isSelected : [])
            }
        }
        .background(alignment: .bottom) {
            window { Capsule().fill(.white.opacity(0.18)).strokeBorder(.white.opacity(0.35)) }
                .background(.thinMaterial, in: .capsule)
        }
        .overlay(alignment: .bottom) {
            window {
                HStack {
                    arrow("chevron.left", to: current - 1)
                    Spacer()
                    arrow("chevron.right", to: current + 1)
                }
            }
        }
        .padding(.horizontal)
        .sensoryFeedback(.selection, trigger: current)
    }

    /// Something laid over the rounds on screen, sliding with them.
    private func window(@ViewBuilder _ content: () -> some View) -> some View {
        let content = content()
        return GeometryReader { proxy in
            let segment = proxy.size.width / CGFloat(rounds.count)
            content.frame(width: segment * CGFloat(span)).offset(x: segment * CGFloat(current)).animation(.move, value: current)
        }
        .frame(height: 34)
    }

    /// The bigger the round, the more lines; a trophy for the final.
    @ViewBuilder private func glyph(_ index: Int) -> some View {
        if index == rounds.count - 1 {
            Image(systemName: "trophy").font(.caption.weight(.semibold)).foregroundStyle(.quiet)
        } else {
            VStack(spacing: 2.5) {
                ForEach(0..<min(rounds.count - index, 4), id: \.self) { _ in Capsule().fill(.quiet).frame(width: 16, height: 1.5) }
            }
        }
    }

    /// Small, but the rounds under it are full-size targets that lead to the same place.
    @ViewBuilder private func arrow(_ symbol: String, to index: Int) -> some View {
        if index >= 0, index + span <= rounds.count {
            Button { go(index) } label: {
                Image(systemName: symbol).font(.caption2.weight(.heavy)).foregroundStyle(.white).frame(width: 24, height: 34).contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHidden(true)
        }
    }
}

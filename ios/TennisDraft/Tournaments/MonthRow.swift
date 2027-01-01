import SwiftUI

/// A month to come, closed: its name, how many tournaments of each category, and how many I joined, on the colour of the court it
/// is mostly played on. A tap opens it into its cards.
struct MonthRow<Cards: View>: View {
    let title: String
    let tournaments: [Tournament]
    let joined: Int
    @Binding var open: Bool
    @ViewBuilder let cards: Cards

    var body: some View {
        DisclosureGroup(isExpanded: $open) { cards } label: {
            VStack(alignment: .leading, spacing: 8) {
                AdaptiveStack(alignment: .firstTextBaseline, spacing: Space.item) {
                    Text(title).font(.title3.bold()).frame(maxWidth: .infinity, alignment: .leading)
                    if joined > 0 { Text(.tournamentsJoinedCount(count: joined)).font(.subheadline).foregroundStyle(.quiet) }
                }
                Wrap(spacing: 6) {
                    ForEach(Category.allCases, id: \.self) { category in
                        let count = tournaments.count { $0.category == category && !$0.test }
                        if count > 0 { CategoryCount(category: category, count: count) }
                    }
                }
            }
            .accessibilityElement(children: .combine)
        }
        .disclosureGroupStyle(MonthStyle(part: CourtPart(mostIn: tournaments)))
    }
}

/// The row is a card of its own, and what it opens comes under it.
private struct MonthStyle: DisclosureGroupStyle {
    let part: CourtPart

    func makeBody(configuration: Configuration) -> some View {
        VStack(spacing: Space.item) {
            Button { withAnimation(.move) { configuration.isExpanded.toggle() } } label: {
                HStack(spacing: Space.item) {
                    configuration.label.frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(.quiet)
                        .rotationEffect(.degrees(configuration.isExpanded ? 180 : 0))
                }
            }
            .accessibilityValue(Text(verbatim: "")) // the system says expanded or collapsed
            .padding(.horizontal, Space.card).padding(.vertical, Space.row)
            .pane()
            .environment(\.theme, part.theme)
            if configuration.isExpanded {
                VStack(spacing: Space.item) { configuration.content }.padding(.bottom, Space.item).transition(.arrive)
            }
        }
    }
}

extension CourtPart {
    /// The court that weighs most in the points of these tournaments; the first of the season when two are level.
    init(mostIn tournaments: [Tournament]) {
        let weights = Dictionary(tournaments.map { (CourtPart(groundOf: $0), $0.category.multiplier) }, uniquingKeysWith: +)
        self = Self.allCases.reduce(.australia) { (weights[$1] ?? 0) > (weights[$0] ?? 0) ? $1 : $0 }
    }
}

/// Side by side, and on the next line when there is no more room.
private struct Wrap: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let frames = frames(subviews, in: proposal.width ?? .infinity)
        return CGSize(width: frames.map(\.maxX).max() ?? 0, height: frames.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, frame) in zip(subviews, frames(subviews, in: bounds.width)) {
            view.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: .unspecified)
        }
    }

    private func frames(_ subviews: Subviews, in width: CGFloat) -> [CGRect] {
        var next = CGPoint.zero, low = 0.0
        return subviews.map { view in
            let size = view.sizeThatFits(.unspecified)
            if next.x > 0, next.x + size.width > width + 0.5 { next = CGPoint(x: 0, y: low + spacing) }
            defer { next.x += size.width + spacing; low = max(low, next.y + size.height) }
            return CGRect(origin: next, size: size)
        }
    }
}

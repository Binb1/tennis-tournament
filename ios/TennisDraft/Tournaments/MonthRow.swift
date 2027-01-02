import SwiftUI

/// A month. Closed, it is a row: its name, how many tournaments of each category, and how many I joined, on the colour of the court
/// it is mostly played on. A tap opens it: the row becomes the title of its cards, as `CourtHeader`, and a tap on it closes them.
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
                if !open {
                    Wrap(spacing: 6) {
                        ForEach(Category.allCases, id: \.self) { category in
                            let count = tournaments.count { $0.category == category && !$0.test }
                            if count > 0 { CategoryCount(category: category, count: count) }
                        }
                    }
                    .transition(.opacity)
                }
            }
            .accessibilityElement(children: .combine)
        }
        .disclosureGroupStyle(MonthStyle(part: CourtPart(mostIn: tournaments)))
    }
}

/// The card of the row fades under its words, which stay and move to the place of a title.
private struct MonthStyle: DisclosureGroupStyle {
    let part: CourtPart

    func makeBody(configuration: Configuration) -> some View {
        let open = configuration.isExpanded
        VStack(spacing: 0) {
            Button { withAnimation(.move) { configuration.isExpanded.toggle() } } label: {
                HStack(spacing: Space.item) {
                    configuration.label.frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(.quiet)
                        .rotationEffect(.degrees(open ? 180 : 0))
                }
                .padding(.horizontal, open ? 4 : Space.card).padding(.vertical, open ? 0 : Space.row)
                .frame(minHeight: 44)
                .background { CardSurface(shape: .card).environment(\.theme, part.theme).opacity(open ? 0 : 1) }
                .contentShape(.rect)
            }
            .buttonStyle(.pressable)
            .accessibilityValue(Text(verbatim: "")) // the system says expanded or collapsed
            .accessibilityAddTraits(open ? .isHeader : [])
            if open {
                // Under it, the air between two sections.
                VStack(spacing: Space.item) { configuration.content }.padding(.bottom, 24 - Space.header).transition(.arrive)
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

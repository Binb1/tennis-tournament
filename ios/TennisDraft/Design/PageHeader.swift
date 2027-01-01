import SwiftUI

extension CourtPage where Tabs == EmptyView {
    /// A printed page without tabs.
    init(@ViewBuilder header: () -> Header, @ViewBuilder content: () -> Content) {
        self.init(header: header, tabs: { EmptyView() }, content: content)
    }
}

/// The header of a `CourtPage`, over the lines of the court or under the tournament's stadium: big letters or figures in the middle, then what goes with them.
struct PageHeader<Content: View>: View {
    var title: String?
    @ViewBuilder let content: Content
    @Environment(\.pageArena) private var arena

    var body: some View {
        VStack(spacing: 8) {
            if let title {
                Text(title)
                    .font(.display(46))
                    .textCase(.uppercase)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .lineSpacing(-8)
                    .minimumScaleFactor(0.6)
                    .accessibilityAddTraits(.isHeader)
            }
            content
        }
        .frame(maxWidth: .infinity)
        .padding(.top, arena?.titleTop ?? 34) // the court
        .padding(.bottom, 2)
    }
}

extension PageHeader where Content == EmptyView {
    init(title: String) { self.init(title: title) {} }
}

/// A big number over what it counts. It rolls up as it arrives, then each time it changes.
struct BigFigure: View {
    let value: Int
    let label: String
    /// What it gave, under the label: "+30 pts".
    var note: String?
    var size: CGFloat = 80
    /// "4th" for a rank, "–" for none yet.
    var format: (Int) -> String = { $0.formatted(.number) }
    @State private var shown = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            Text(format(shown))
                .font(.display(size))
                .textCase(.uppercase)
                .contentTransition(reduceMotion ? .identity : .numericText(value: Double(shown)))
                .lineLimit(1)
                .minimumScaleFactor(0.4)
            Group {
                Text(label).foregroundStyle(.quiet)
                if let note { Text(note).fontWeight(.semibold) }
            }
            .font(size < 60 ? .caption : .subheadline).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .onChange(of: value, initial: true) {
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.7)) { shown = value }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: [format(value), label, note].compactMap { $0 }.joined(separator: " ")))
    }
}

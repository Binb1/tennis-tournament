import SwiftUI

extension CourtPage where Tabs == EmptyView {
    /// A printed page without tabs.
    init(@ViewBuilder header: () -> Header, @ViewBuilder content: () -> Content) {
        self.init(header: header, tabs: { EmptyView() }, content: content)
    }
}

/// The header of a `CourtPage`, over the lines of the court: big letters or figures in the middle, then what goes with them.
struct PageHeader<Content: View>: View {
    var title: String?
    @ViewBuilder let content: Content
    #if DEBUG
    @Environment(\.headerTop) private var top
    #else
    private let top: CGFloat = 34
    #endif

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
        .padding(.top, top) // the court
        .padding(.bottom, 2)
    }
}

extension PageHeader where Content == EmptyView {
    init(title: String) { self.init(title: title) {} }
}

extension View {
    /// The bar takes the page's name once the big one has gone under it.
    func barTitle(_ title: String) -> some View { modifier(BarTitle(title: title)) }
}

private struct BarTitle: ViewModifier {
    let title: String
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 80 } action: { _, under in
                withAnimation(.arrive) { shown = under }
            }
            .toolbar {
                ToolbarItem(placement: .principal) { PageTitle(title: title).opacity(shown ? 1 : 0) }
            }
    }
}

/// A big number over what it counts. It rolls up as it arrives, then each time it changes.
struct BigFigure: View {
    let value: Int
    let label: String
    var size: CGFloat = 80
    /// "4th" for a rank.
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
            Text(label).font(size < 60 ? .caption : .subheadline).foregroundStyle(.quiet).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .onChange(of: value, initial: true) {
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.7)) { shown = value }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(format(value)) \(label)"))
    }
}

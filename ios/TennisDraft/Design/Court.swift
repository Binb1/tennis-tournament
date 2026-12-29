import SwiftUI

/// The background of every screen: the deep, calm colour of the court. A tournament's page has its print at the top, which
/// drifts up at half the pace of the page.
struct Court: View {
    fileprivate var scroll: ScrollOffset?
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        theme.canvas(scheme)
            .overlay(alignment: .top) {
                if let scroll {
                    let height: CGFloat = 480
                    CourtPrint(crop: .page)
                        .frame(height: height)
                        .scaleEffect(1 + max(0, -scroll.y) / height, anchor: .top) // pulled down, it stretches
                        .offset(y: -max(0, scroll.y) * (reduceMotion ? 1 : 0.5))
                }
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}

/// How far a page is scrolled. Only the print reads it: the page is not drawn again at each step.
@Observable
private final class ScrollOffset {
    var y: CGFloat = 0
}

// MARK: - The page

/// A page of cards: each `Section` is a title and one pane of glass with its rows. Buttons and links of a row take the
/// whole row. A row marked `onCourtRow` sits on the court itself.
struct CourtList<Content: View>: View {
    /// With the print of the court at the top.
    var printed = false
    var spacing: CGFloat = 24
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: spacing) {
                Group(sections: content) { sections in
                    ForEach(sections) { section in
                        if !section.content.isEmpty { CardSection(section: section).transition(ArriveTransition()) }
                    }
                }
            }
            .padding(.horizontal, Space.card)
            .padding(.top, Space.header)
            .padding(.bottom, 28)
        }
        .buttonStyle(RowStyle())
        .disclosureGroupStyle(RowDisclosureStyle())
        .labeledContentStyle(RowLabeledStyle())
        .environment(\.colorScheme, .dark)
        .tint(.white)
        .foregroundStyle(.white)
        .onCourt(printed: printed)
    }
}

private struct CardSection: View {
    let section: SectionConfiguration

    var body: some View {
        VStack(alignment: .leading, spacing: Space.header) {
            if !section.header.isEmpty { section.header.padding(.horizontal, 4) }
            if section.content.allSatisfy(\.containerValues.onCourt) {
                VStack(alignment: .leading, spacing: Space.item) { section.content }.frame(maxWidth: .infinity, alignment: .leading)
            } else {
                // A ranking has more than a thousand rows: only those on screen are made.
                let layout = section.content.count > 40
                Group { if layout { LazyVStack(spacing: 0) { rows } } else { VStack(spacing: 0) { rows } } }.pane()
            }
            if !section.footer.isEmpty { section.footer.font(.footnote).foregroundStyle(.quiet).padding(.horizontal, 4) }
        }
    }

    private var rows: some View {
        ForEach(section.content) { row in
            row
                .frame(maxWidth: .infinity, minHeight: 26, alignment: .leading)
                .padding(.horizontal, Space.card)
                .padding(.vertical, Space.row)
                .background { if row.containerValues.mine { Color.white.opacity(0.12) } }
                .overlay(alignment: .top) { if row.id != section.content.first?.id { RowDivider().padding(.leading, Space.card) } }
        }
    }
}

struct RowDivider: View {
    var body: some View { Rectangle().fill(.white.opacity(0.14)).frame(height: 0.5) }
}

extension ContainerValues {
    @Entry fileprivate var onCourt = false
    @Entry fileprivate var mine = false
}

extension View {
    /// Content of a `CourtList` that sits on the court itself, without a pane: a button, a note, a card of its own.
    func onCourtRow() -> some View { containerValue(\.onCourt, true) }

    /// My row in a ranking: a little lighter.
    func myRow(_ mine: Bool) -> some View { containerValue(\.mine, mine) }

    /// Small text on the court.
    func courtNote() -> some View { font(.footnote).foregroundStyle(.quiet).padding(.horizontal, 4).onCourtRow() }

    /// Puts a screen of a `CourtStack` on the court.
    func onCourt(printed: Bool = false) -> some View { modifier(OnCourt(printed: printed)) }
}

private struct RowDisclosureStyle: DisclosureGroupStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(spacing: Space.row) {
            Button { withAnimation(.snappy) { configuration.isExpanded.toggle() } } label: {
                HStack(spacing: Space.item) {
                    configuration.label.frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(.quiet)
                        .rotationEffect(.degrees(configuration.isExpanded ? 180 : 0))
                }
            }
            .accessibilityValue(Text(verbatim: "")) // the system says expanded or collapsed
            if configuration.isExpanded {
                VStack(spacing: Space.row) {
                    ForEach(subviews: configuration.content) { row in
                        RowDivider()
                        row.frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .transition(ArriveTransition())
            }
        }
    }
}

private struct RowLabeledStyle: LabeledContentStyle {
    func makeBody(configuration: Configuration) -> some View {
        AdaptiveStack(spacing: Space.item) {
            configuration.label.frame(maxWidth: .infinity, alignment: .leading)
            configuration.content
        }
    }
}

/// A section's title, written on the court.
struct CourtHeader: View {
    let title: String

    init(_ title: String) { self.title = title }
    init(_ title: LocalizedStringResource) { self.title = String(localized: title) }

    var body: some View {
        Text(title).font(.title3.bold()).foregroundStyle(.white).accessibilityAddTraits(.isHeader)
    }
}

// MARK: - The stack

/// A navigation stack on the court: its titles and the status bar are white, in light mode as in dark.
struct CourtStack<Content: View>: View {
    enum Layer { case page, cover, sheet }

    /// A cover or a sheet opens from another stack, which already hides the player's mode. A sheet has no court of its own:
    /// it is one pane of frosted glass over the page.
    var layer = Layer.page
    @Environment(\.theme) private var theme
    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.playerScheme) private var playerScheme
    @Environment(\.cardScheme) private var cardScheme
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @ViewBuilder let content: Content
    private var scheme: ColorScheme { playerScheme ?? systemScheme }

    var body: some View {
        NavigationStack { content }
            .tint(.white) // the bars and the alerts
            .environment(\.colorScheme, .dark)
            .environment(\.cardScheme, layer == .page ? scheme : cardScheme)
            .environment(\.inSheet, layer == .sheet)
            .presentationBackground {
                theme.canvas(cardScheme).opacity(opaque ? 1 : 0.62).background(.ultraThinMaterial).environment(\.colorScheme, .dark)
            }
    }
}

extension EnvironmentValues {
    /// The player's light or dark mode, when an ancestor has already forced the whole tree dark (the tab bar).
    @Entry var playerScheme: ColorScheme? = nil

    /// The player's light or dark mode: the court by day or by night. The rest of the tree is always dark, for white text
    /// and dark glass.
    @Entry var cardScheme = ColorScheme.light

    /// On the glass of a sheet, not on the court.
    @Entry fileprivate var inSheet = false
}

private struct OnCourt: ViewModifier {
    let printed: Bool
    @State private var scroll = ScrollOffset()
    /// The large title has left the page for the bar.
    @State private var scrolled = false
    @Environment(\.inSheet) private var inSheet
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme

    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background { if !inSheet { Court(scroll: printed ? scroll : nil) } }
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, y in
                if printed { scroll.y = y }
                if scrolled != (y > 40) { scrolled = y > 40 }
            }
            .scrollEdgeEffectStyle(.soft, for: .top)
            // Through the glass alone, the cards would mix with the bar's title: they sink into the court under it.
            // A print is dark enough by itself.
            .overlay(alignment: .top) {
                if !printed, !inSheet {
                    let canvas = theme.canvas(scheme)
                    Color.clear.frame(height: 24)
                        .background(LinearGradient(stops: [.init(color: canvas.opacity(0.9), location: 0.45), .init(color: canvas.opacity(0.55), location: 0.75), .init(color: canvas.opacity(0), location: 1)], startPoint: .top, endPoint: .bottom), ignoresSafeAreaEdges: .top)
                        .opacity(scrolled ? 1 : 0)
                        .animation(.smooth(duration: 0.2), value: scrolled)
                        .allowsHitTesting(false)
                }
            }
            .toolbarColorScheme(.dark, for: .navigationBar)
    }
}

extension View {
    /// Attaches an alert to a screen: `.alertOffCourt { $0.alert(...) { ... } }`. It is dark glass with white text, like the cards.
    func alertOffCourt(@ViewBuilder _ alert: (Color) -> some View) -> some View {
        modifier(OffCourt(alert: alert(Color.clear)))
    }
}

private struct OffCourt<Alert: View>: ViewModifier {
    let alert: Alert

    func body(content: Content) -> some View {
        content.background { alert.environment(\.colorScheme, .dark) }
    }
}

import SwiftUI

/// The background of every screen: the floor of the court. A page with a header has the print of its court over it, or the
/// stadium of its tournament, which leaves with the header.
struct Court: View {
    fileprivate var scroll: ScrollOffset?
    @Environment(\.pageArena) private var arena

    var body: some View {
        Color.clear
            .overlay(alignment: .top) { CourtFloor(wall: scroll == nil) }
            .overlay(alignment: .top) {
                if let scroll {
                    let height = scroll.wall + 160
                    print(scroll)
                        .frame(height: height)
                        .scaleEffect(1 + max(0, -scroll.y) / height, anchor: .top) // pulled down, it stretches
                        .offset(y: -max(0, scroll.y))
                }
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }

    @ViewBuilder private func print(_ scroll: ScrollOffset) -> some View {
        if let arena {
            ArenaHeader(scene: arena, bar: scroll.inset, wall: scroll.wall)
        } else if CourtArt.page == nil {
            CourtPrint(crop: .page(bar: scroll.inset, wall: scroll.wall))
        }
    }
}

/// How far a page is scrolled, and where its header ends. Only the print reads it: the page is not drawn again at each step.
@Observable
private final class ScrollOffset {
    var y: CGFloat = 0
    /// The height of the bars.
    var inset: CGFloat = 0
    var header: CGFloat = 0
    /// The wall passes just under the header, so that its words sit on one colour.
    var wall: CGFloat { inset + header + 4 }
}

// MARK: - The page

/// A page of cards: each `Section` is a title and one pane with its rows. Buttons and links of a row take the
/// whole row. A row marked `onCourtRow` sits on the court itself.
struct CourtList<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            CourtSections { content }.padding(.top, Space.header)
        }
        .modifier(CourtStyle())
        .onCourt()
    }
}

/// A page of cards with the print of its court at the top: a header on the court, then tabs, which stay under the bar once
/// the header has left.
struct CourtPage<Header: View, Tabs: View, Content: View>: View {
    @ViewBuilder let header: Header
    @ViewBuilder let tabs: Tabs
    @ViewBuilder let content: Content
    @State private var scroll = ScrollOffset()
    @State private var pinned = false
    @Environment(\.accessibilityReduceTransparency) private var opaque

    var body: some View {
        ScrollViewReader { page in
            ScrollView {
                LazyVStack(spacing: 0, pinnedViews: .sectionHeaders) {
                    header.padding(.horizontal, Space.card).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { scroll.header = $0 + 44 }
                    Section {
                        CourtSections { content }.padding(.top, Space.item)
                    } header: {
                        // What passes under the bar and the tabs sinks into the court.
                        tabs.frame(height: 44).padding(.horizontal, Space.card)
                            .background { Veil(scroll: scroll).opacity(pinned ? 1 : 0) }
                    }
                }
            }
            .environment(\.pageScroll, page)
        }
        .modifier(CourtStyle())
        .scrollEdgeEffectHidden(opaque, for: .top) // a plain band over the stadium: `Veil` does it once the page is scrolled
        .background { Court(scroll: scroll) }
        .underBar { Veil(scroll: scroll, fade: Tabs.self == EmptyView.self ? 14 : 10).opacity(pinned ? 1 : 0) }
        .onScrollGeometryChange(for: CGPoint.self) { CGPoint(x: $0.contentInsets.top, y: $0.contentOffset.y + $0.contentInsets.top) } action: { _, new in
            scroll.y = new.y
            scroll.inset = new.x
            // The name has left.
            if pinned != (new.y > scroll.header - 90) { withAnimation(.smooth(duration: 0.2)) { pinned.toggle() } }
        }
        .toolbarColorScheme(.dark, for: .navigationBar)
    }
}

/// The page's own background again, over what scrolls away: solid, then fading out below its lower edge. A sheet has no
/// court: there it is a plain colour.
private struct Veil: View {
    var scroll: ScrollOffset?
    var fade: CGFloat = 14
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme
    @Environment(\.inSheet) private var inSheet

    var body: some View {
        GeometryReader { proxy in
            if inSheet {
                theme.canvas(scheme)
            } else {
                Court(scroll: scroll).offset(y: -proxy.frame(in: .global).minY) // as it is on the screen
            }
        }
        .mask {
            VStack(spacing: 0) {
                Color.black
                LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: fade)
            }
        }
        .padding(.bottom, -fade)
        .allowsHitTesting(false)
    }
}

private struct CourtStyle: ViewModifier {
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme
    @Environment(\.inSheet) private var inSheet

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                // Cards are dimmed as they pass under the tab bar: through its glass the names stay readable.
                Color.clear.frame(height: 0).background(alignment: .top) {
                    // Down to the edge of the screen, also from above a button over the page.
                    LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: theme.canvas(scheme).opacity(0.55), location: 0.15)], startPoint: .top, endPoint: .bottom)
                        .frame(height: 200).opacity(inSheet ? 0 : 1)
                }
                .allowsHitTesting(false).accessibilityHidden(true)
            }
            .buttonStyle(RowStyle())
            .disclosureGroupStyle(RowDisclosureStyle())
            .labeledContentStyle(RowLabeledStyle())
            .environment(\.colorScheme, .dark)
            .tint(.white)
            .foregroundStyle(.white)
    }
}

private struct CourtSections<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.longPage) private var long

    @ViewBuilder private func layout(@ViewBuilder _ sections: () -> some View) -> some View {
        if long { LazyVStack(alignment: .leading, spacing: 24, content: sections) } else { VStack(alignment: .leading, spacing: 24, content: sections) }
    }

    var body: some View {
        layout {
            Group(sections: content) { sections in
                ForEach(sections) { section in
                    if !section.content.isEmpty { CardSection(section: section).transition(.arrive) }
                }
            }
        }
        .padding(.horizontal, Space.card)
        .padding(.bottom, 28)
    }
}

private struct CardSection: View {
    let section: SectionConfiguration

    var body: some View {
        VStack(alignment: .leading, spacing: Space.header) {
            if !section.header.isEmpty { section.header.padding(.horizontal, 4) }
            if section.content.allSatisfy(\.containerValues.onCourt) {
                // So are the cards of a long season.
                Group {
                    if section.content.count > 15 { LazyVStack(alignment: .leading, spacing: Space.item) { section.content } } else { VStack(alignment: .leading, spacing: Space.item) { section.content } }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                // A ranking has more than a thousand rows: only those on screen are made.
                let layout = section.content.count > 40
                Group { if layout { LazyVStack(spacing: 0) { rows } } else { VStack(spacing: 0) { rows } } }.pane(raised: !layout)
            }
            if !section.footer.isEmpty { section.footer.font(.footnote).foregroundStyle(.quiet).padding(.horizontal, 4) }
        }
    }

    @ViewBuilder private func line(over row: Subview) -> some View {
        if row.containerValues.ground == nil { RowDivider().padding(.leading, Space.card) } else { Chalk() }
    }

    private var rows: some View {
        ForEach(section.content) { row in
            row
                .frame(maxWidth: .infinity, minHeight: 26, alignment: .leading)
                .padding(.horizontal, Space.card)
                .padding(.vertical, Space.row)
                .background { if row.containerValues.ground == .shade || row.containerValues.ground == .mine { Color.shade } }
                .overlay(alignment: .top) { if row.id != section.content.first?.id { line(over: row) } }
                .overlay(alignment: .bottom) { if row.containerValues.ground == .mine { Chalk() } }
        }
    }
}

/// What a row of a card stands on: the court, the shade beside it, or for my row in a ranking, the shade between two lines.
enum RowGround { case court, shade, mine }

struct RowDivider: View {
    var body: some View { Rectangle().fill(.white.opacity(0.14)).frame(height: 0.5) }
}

extension ContainerValues {
    @Entry fileprivate var onCourt = false
    @Entry fileprivate var ground: RowGround?
}

extension View {
    /// Content of a `CourtList` that sits on the court itself, without a pane: a button, a note, a card of its own.
    func onCourtRow() -> some View { containerValue(\.onCourt, true) }

    /// The rows of a run are parted by the lines of the court; those of every other card by a hairline.
    func rowGround(_ ground: RowGround?) -> some View { containerValue(\.ground, ground) }

    /// My row in a ranking.
    func myRow(_ mine: Bool) -> some View { rowGround(mine ? .mine : nil) }

    /// Small text on the court.
    func courtNote() -> some View { font(.footnote).foregroundStyle(.quiet).padding(.horizontal, 4).onCourtRow() }

    /// Puts a screen of a `CourtStack` on the court.
    func onCourt() -> some View { modifier(OnCourt()) }
}

private extension View {
    /// Between a page and the bar over it.
    func underBar(@ViewBuilder _ cover: () -> some View) -> some View {
        let cover = cover()
        return overlay(alignment: .top) {
            Color.clear.frame(height: 0).background(alignment: .bottom) { cover.frame(height: 200) }.allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

extension View {
    /// A screen's title in the brand's fonts: big at the top of the page, then small in the bar once the page is scrolled; or
    /// only small.
    func pageTitle(_ title: String, large: Bool = false) -> some View { modifier(BarTitle(title: title, large: large)) }
    func pageTitle(_ title: LocalizedStringResource, large: Bool = false) -> some View { pageTitle(String(localized: title), large: large) }
}

private struct BarTitle: ViewModifier {
    let title: String
    let large: Bool
    @State private var scrolled = false

    func body(content: Content) -> some View {
        content
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(large ? .large : .inline)
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 40 } action: { _, new in
                withAnimation(.arrive) { scrolled = new }
            }
            .toolbar {
                if large {
                    ToolbarItem(placement: .largeTitle) {
                        Text(title).font(.display(40)).textCase(.uppercase).lineLimit(1).minimumScaleFactor(0.6)
                            .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading).foregroundStyle(.white).accessibilityAddTraits(.isHeader)
                    }
                }
                ToolbarItem(placement: .principal) {
                    Text(title).font(.headline).lineLimit(1).foregroundStyle(.white).opacity(large && !scrolled ? 0 : 1)
                        .accessibilityHidden(large && !scrolled).accessibilityAddTraits(.isHeader)
                }
            }
    }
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
                .transition(.arrive)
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

    /// A `CourtList` of many cards: only the sections on screen are made.
    @Entry var longPage = false

    /// Scrolls the page to one of its rows.
    @Entry fileprivate(set) var pageScroll: ScrollViewProxy?

    /// On the glass of a sheet, not on the court.
    @Entry fileprivate var inSheet = false
}

private struct OnCourt: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var opaque
    /// The large title has left the page for the bar.
    @State private var scrolled = false
    @Environment(\.inSheet) private var inSheet

    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background { if !inSheet { Court() } }
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 40 } action: { _, new in scrolled = new }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .scrollEdgeEffectHidden(opaque, for: .top) // a plain band over the court
            // Through the glass alone, the cards would mix with the bar's title: they sink into the court under it.
            .underBar {
                Veil().opacity(scrolled ? 1 : 0).animation(.smooth(duration: 0.2), value: scrolled)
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

// MARK: - The search of a ranking

/// The field over a ranking that keeps the rows with these words. In use, it goes to the top of the page: the keyboard would
/// cover the rows found.
struct SearchRow: View {
    let prompt: LocalizedStringResource
    @Binding var query: String
    @Environment(\.pageScroll) private var page
    @FocusState private var typing: Bool

    var body: some View {
        HStack(spacing: Space.item) {
            Image(systemName: "magnifyingglass").foregroundStyle(.quiet).accessibilityHidden(true)
            TextField(text: $query, prompt: Text(prompt).foregroundStyle(.hint)) { Text(prompt) }
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
                .focused($typing)
            if !query.isEmpty {
                Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.quiet).padding(10).contentShape(.rect) }
                    .buttonStyle(.plain).padding(-10).accessibilityLabel(Text(.shellClearSearch))
            }
        }
        .id("search")
        .onChange(of: typing) {
            if typing { withAnimation(.snappy) { page?.scrollTo("search", anchor: UnitPoint(x: 0.5, y: 0.13)) } } // under the tabs
        }
    }
}

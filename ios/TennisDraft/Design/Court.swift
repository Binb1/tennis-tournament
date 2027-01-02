import SwiftUI

/// The background of every screen: the floor of the court.
struct Court: View {
    var body: some View {
        Color.clear.overlay(alignment: .top) { CourtFloor() }.ignoresSafeArea().accessibilityHidden(true)
    }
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

/// A page of cards with a header on the court, or under the stadium of its tournament, then tabs, which stay under the bar once
/// the header has left. The bar then takes the name of the page (`barTitle`).
struct CourtPage<Header: View, Tabs: View, Content: View>: View {
    /// The content makes do with the height there is (`pageRoom`): the page does not scroll.
    var fits = false
    @ViewBuilder let header: Header
    @ViewBuilder let tabs: Tabs
    @ViewBuilder let content: Content
    /// The height of the header, of the bars, and of what is under them.
    @State private var headerHeight = 0.0
    @State private var bars = 0.0
    @State private var room = 0.0
    /// The name has left.
    @State private var scrolled = false
    @Environment(\.barTitle) private var title
    @Environment(\.pageArena) private var arena
    @Environment(\.accessibilityReduceTransparency) private var opaque

    private var tabbed: Bool { Tabs.self != EmptyView.self }

    var body: some View {
        ScrollViewReader { page in
            ScrollView {
                VStack(spacing: 0) {
                    header.padding(.horizontal, Space.card)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
                        .background(alignment: .top) { if let arena { stadium(arena) } }
                    LazyVStack(spacing: 0, pinnedViews: .sectionHeaders) {
                        Section {
                            CourtSections { content }.padding(.top, fits ? 0 : Space.item)
                                // As high as the screen: the tabs stay where they are over a short page too.
                                .frame(minHeight: tabbed && !fits ? max(0, room - 44) : 0, alignment: .top)
                        } header: {
                            tabs.frame(height: 44).padding(.horizontal, Space.card).background { if tabbed { Veil() } }
                        }
                    }
                    .id(PageScroll.content)
                }
            }
            .environment(\.pageScroll, PageScroll(proxy: page, pinned: scrolled))
            .environment(\.pageRoom, max(0, room - headerHeight - 44 - CourtSections<Content>.end))
        }
        .scrollDismissesKeyboard(.immediately)
        .scrollEdgeEffectHidden(opaque && !scrolled, for: .top) // then a plain band, which would cut the stadium
        .toolbarBackgroundVisibility(tabbed ? .hidden : .automatic, for: .navigationBar) // the tabs bring their own (`Veil`)
        .modifier(CourtStyle())
        .onCourt()
        .onScrollGeometryChange(for: CGSize.self) {
            CGSize(width: $0.contentInsets.top, height: $0.containerSize.height) // without its insets
        } action: { _, new in (bars, room) = (new.width, new.height) }
        .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > headerHeight - 46 } action: { _, new in
            withAnimation(.arrive) { scrolled = new }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .principal) { PageTitle(title: title).opacity(scrolled ? 1 : 0) } }
    }

    /// From the top of the screen down to the first cards. It leaves with the header; pulled down, it stretches.
    private func stadium(_ arena: ArenaScene) -> some View {
        let height = bars + headerHeight + 208
        return ArenaHeader(scene: arena, bar: bars)
            .frame(height: height)
            .visualEffect { stadium, page in
                let pulled = max(0, page.frame(in: .scrollView).minY)
                return stadium.scaleEffect(1 + pulled / height, anchor: .top).offset(y: -pulled)
            }
            .offset(y: -bars)
            .frame(height: 0, alignment: .top)
    }
}

/// The page's own background again, behind the tabs that stay at the top and up to the edge of the screen: what scrolls away sinks
/// into it. It is whole when the small title comes.
private struct Veil: View {
    var body: some View {
        GeometryReader { tabs in
            Court().offset(y: -tabs.frame(in: .global).minY) // as it is on the screen
        }
        .mask(alignment: .bottom) {
            VStack(spacing: 0) {
                Color.black
                LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 10)
            }
            .padding(.top, -200).padding(.bottom, -10)
        }
        .visualEffect { veil, tabs in veil.opacity(1 - min(1, max(0, tabs.frame(in: .scrollView).minY / 40 - 1))) }
        .allowsHitTesting(false)
    }
}

private struct CourtStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .buttonStyle(RowStyle())
            .disclosureGroupStyle(RowDisclosureStyle())
            .labeledContentStyle(RowLabeledStyle())
            .tint(.white)
            .foregroundStyle(.white)
    }
}

private struct CourtSections<Content: View>: View {
    /// Under the last card.
    static var end: CGFloat { 28 }
    @ViewBuilder let content: Content

    var body: some View {
        Group(sections: content) { sections in
            let shown = sections.filter { !$0.content.isEmpty }
            VStack(alignment: .leading, spacing: 24) { ForEach(shown) { CardSection(section: $0).transition(.arrive) } }
                // What was loading is there, a note comes, a month opens: always the same movement.
                .animation(.arrive, value: shown.map(\.id))
        }
        .padding(.horizontal, Space.card)
        .padding(.bottom, Self.end)
    }
}

private struct CardSection: View {
    let section: SectionConfiguration

    var body: some View {
        VStack(alignment: .leading, spacing: Space.header) {
            if !section.header.isEmpty { section.header.padding(.horizontal, 4) }
            if section.content.allSatisfy(\.containerValues.onCourt) {
                // The cards of a long season: only those on screen are made. (Not the sections of a page: under a
                // large title, a lazy page does not go back up after a pull to refresh.)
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

extension View {
    /// A screen's title in the brand's fonts: big at the top of the page, then small in the bar once the page is scrolled; or
    /// only small. The system moves it from one to the other.
    func pageTitle(_ title: String, large: Bool = false) -> some View { modifier(BarTitle(title: title, large: large)) }
    func pageTitle(_ title: LocalizedStringResource, large: Bool = false) -> some View { pageTitle(String(localized: title), large: large) }

    /// The name of a `CourtPage`, for its bar.
    func barTitle(_ title: String) -> some View { environment(\.barTitle, title) }
}

private struct BarTitle: ViewModifier {
    let title: String
    let large: Bool

    func body(content: Content) -> some View {
        content
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(large ? .large : .inline)
            .toolbar {
                if large {
                    ToolbarItem(placement: .largeTitle) {
                        Text(title).font(.display(40)).textCase(.uppercase).lineLimit(1).minimumScaleFactor(0.6)
                            .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading).foregroundStyle(.white).accessibilityAddTraits(.isHeader)
                    }
                }
            }
    }
}

private struct RowDisclosureStyle: DisclosureGroupStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(spacing: Space.row) {
            Button { withAnimation(.move) { configuration.isExpanded.toggle() } } label: {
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

/// A navigation stack on the court.
struct CourtStack<Content: View>: View {
    /// In a sheet, which has no court of its own: it is one pane of frosted glass over the page, in the court's colour.
    var inSheet = false
    @ViewBuilder let content: Content
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var opaque

    var body: some View {
        let stack = NavigationStack { content }
            .tint(.white) // the bars and the alerts
            .environment(\.inSheet, inSheet)
        if inSheet {
            stack.presentationBackground { theme.canvas(scheme).opacity(opaque ? 1 : 0.62).background(.ultraThinMaterial) }
        } else {
            stack
        }
    }
}

/// The player's light or dark mode: the court by day or by night. The app itself is always dark, for white words and dark glass
/// everywhere (bars, sheets, menus, alerts, keyboard), so this is read from the scene and not from the views.
@Observable
final class Daylight {
    private(set) var scheme = ColorScheme.light

    func follow() {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene else { return }
        scene.windows.forEach { $0.overrideUserInterfaceStyle = .dark } // (`preferredColorScheme` would change the scene's too)
        read(scene)
        scene.registerForTraitChanges([UITraitUserInterfaceStyle.self]) { [weak self] (scene: UIWindowScene, _) in self?.read(scene) }
    }

    private func read(_ scene: UIWindowScene) { scheme = scene.traitCollection.userInterfaceStyle == .dark ? .dark : .light }
}

extension EnvironmentValues {
    /// `Daylight`, for what paints a court.
    @Entry var cardScheme = ColorScheme.light

    /// The page this is on.
    @Entry fileprivate(set) var pageScroll: PageScroll?
    /// The height between its tabs and the bottom bar, before it scrolls.
    @Entry fileprivate(set) var pageRoom = 0.0

    @Entry fileprivate var barTitle = ""

    /// On the glass of a sheet, not on the court.
    @Entry fileprivate var inSheet = false
}

private struct OnCourt: ViewModifier {
    @Environment(\.inSheet) private var inSheet
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme

    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background { if !inSheet { Court() } }
            .scrollEdgeEffectStyle(.soft, for: .all)
            .toolbarBackground(theme.canvas(scheme).opacity(0.93), for: .navigationBar) // once something is under the bar: its title can be read
    }
}

/// Moves a `CourtPage`.
struct PageScroll {
    fileprivate enum Place { case content }
    fileprivate static let content = Place.content
    fileprivate let proxy: ScrollViewProxy
    /// The tabs are at the top of the screen.
    fileprivate let pinned: Bool

    /// Another tab starts at its own top, under the tabs; the header does not move.
    func showContent() { if pinned { proxy.scrollTo(Self.content, anchor: .top) } }
    func show(_ row: some Hashable) { withAnimation(.move) { proxy.scrollTo(row, anchor: UnitPoint(x: 0.5, y: 0.13)) } } // under the tabs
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
        .animation(.arrive, value: query.isEmpty)
        .id("search")
        .onChange(of: typing) {
            if typing { Task { page?.show("search") } } // once the keyboard is on its way: before, the page jumps
        }
    }
}

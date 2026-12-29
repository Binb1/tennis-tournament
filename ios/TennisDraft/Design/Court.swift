import SwiftUI

/// The sizes every screen shares, in points. The screen's margin (16) and the corners of the cards are the system's.
enum Space {
    /// Between two cards.
    static let card: CGFloat = 16
    /// Between a section's title and its card, and above the first card of a page.
    static let header: CGFloat = 8
    /// Above and below the content of a row.
    static let row: CGFloat = 12
    /// A row of one line.
    static let rowHeight: CGFloat = 48
    /// A button on the court.
    static let button: CGFloat = 50
    /// Between the items of a row.
    static let item: CGFloat = 12
    /// Between a title and the line under it.
    static let line: CGFloat = 2
}

/// The background of every screen: the court seen from above, still, with two of its lines running off the edges.
struct Court: View {
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme
    @Environment(\.courtSize) private var courtSize

    var body: some View {
        theme.court(scheme)
            .overlay { if courtSize != .zero { CourtLines().fill(.white.opacity(0.25)) } }
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}

/// A long line leaning across the lower right, and another meeting it from the right edge.
private nonisolated struct CourtLines: Shape {
    func path(in rect: CGRect) -> Path {
        let width = rect.width * 0.06, length = rect.height * 2
        var lines = Path()
        lines.addRect(CGRect(x: 0, y: -length / 2, width: width, height: length))
        lines.addRect(CGRect(x: width, y: rect.height * 0.2, width: length, height: width))
        return lines
            .applying(CGAffineTransform(rotationAngle: .pi / 7))
            .applying(CGAffineTransform(translationX: rect.width * 1.08, y: rect.height * 0.5))
    }

    @MainActor private static var cache: (size: CGSize, image: Image)?

    /// The lines of a court of that size as they show through frosted glass.
    @MainActor static func blurred(_ size: CGSize) -> Image? {
        if let cache, cache.size == size { return cache.image }
        guard size != .zero else { return nil }
        let renderer = ImageRenderer(content: CourtLines().fill(.white).blur(radius: 10).frame(width: size.width, height: size.height))
        renderer.scale = 1 // it is a blur
        guard let image = renderer.uiImage else { return nil }
        cache = (size, Image(uiImage: image))
        return cache?.image
    }
}

/// A list of frosted cards on the court. Titles above the cards sit on the court itself: see `CourtHeader`.
struct CourtList<Content: View>: View {
    @Environment(\.theme) private var theme
    @ViewBuilder let content: Content

    var body: some View {
        List {
            Group { content }
                .listRowInsets(.vertical, Space.row)
                .tint(theme.accent)
                .environment(\.colorScheme, .dark)
                .listRowSeparatorTint(.white.opacity(0.2))
                .listRowBackground(Frost())
        }
        .listSectionSpacing(Space.card)
        .environment(\.defaultMinListRowHeight, Space.rowHeight)
        .contentMargins(.top, Space.header, for: .scrollContent)
        .onCourt()
    }
}

/// Frosted glass behind the rows of a card. The court never moves, so its lines are blurred once and each row shows the
/// part it covers: a `Material` blurs row by row, which leaves a seam between two rows and is slow in a long ranking.
struct Frost: View {
    /// My row in a ranking.
    var mine = false
    /// Without the court's lines, for the many small cards of a bracket.
    var flat = false
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme
    @Environment(\.courtSize) private var courtSize
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        theme.card(scheme)
            .overlay(alignment: .topLeading) {
                if !mine, !flat, !opaque, contrast == .standard, let lines = CourtLines.blurred(courtSize) {
                    // As bright as 4.5:1 allows for the text over them, on the lightest court.
                    lines.opacity(scheme == .dark ? 0.18 : 0.1).visualEffect { lines, row in
                        let origin = row.frame(in: .global).origin
                        return lines.offset(x: -origin.x, y: -origin.y)
                    }
                }
            }
            .overlay { if contrast == .increased { Color.black.opacity(0.35) } }
            .overlay { if mine { Color.white.opacity(0.08) } }
            .clipped()
    }
}

/// A section's title, written on the court.
struct CourtHeader: View {
    let title: String

    init(_ title: String) { self.title = title }
    init(_ title: LocalizedStringResource) { self.title = String(localized: title) }

    var body: some View {
        Text(title).font(.title3.bold()).courtText().textCase(nil)
    }
}

/// White text on the court, with a halo of the court around it: a line behind small text would leave it at 3:1.
private struct CourtText: ViewModifier {
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme

    func body(content: Content) -> some View {
        let court = theme.court(scheme)
        content.foregroundStyle(.white).shadow(color: court, radius: 2).shadow(color: court, radius: 3).shadow(color: court, radius: 3)
    }
}

/// A navigation stack on the court: its titles and the status bar are white, in light mode as in dark.
struct CourtStack<Content: View>: View {
    enum Layer { case page, cover, sheet }

    /// A cover or a sheet opens from another stack, which already hides the player's mode. A sheet has no court of its own:
    /// it is one pane of frosted glass over the page.
    var layer = Layer.page
    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.playerScheme) private var playerScheme
    @Environment(\.cardScheme) private var cardScheme
    @ViewBuilder let content: Content
    @State private var courtSize = CGSize.zero
    private var scheme: ColorScheme { playerScheme ?? systemScheme }

    var body: some View {
        NavigationStack { content }
            .tint(.primary) // the bars and the alerts; the cards of a `CourtList` have the accent
            .environment(\.colorScheme, .dark)
            .environment(\.cardScheme, layer == .page ? scheme : cardScheme)
            .environment(\.inSheet, layer == .sheet)
            .environment(\.courtSize, layer == .sheet || typeSize.isAccessibilitySize ? .zero : courtSize)
            .onGeometryChange(for: CGSize.self) { proxy in
                CGSize(width: proxy.size.width, height: proxy.size.height + proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom)
            } action: { courtSize = $0 }
            .presentationBackground { theme.sheet(cardScheme).opacity(0.85).background(.ultraThinMaterial) }
    }
}

extension EnvironmentValues {
    /// The player's light or dark mode, when an ancestor has already forced the whole tree dark (the tab bar).
    @Entry var playerScheme: ColorScheme? = nil

    /// The player's light or dark mode, which `CourtStack` hides from the bars and `onCourt` gives back to the screen.
    @Entry fileprivate var cardScheme = ColorScheme.light

    /// On the glass of a sheet, not on the court.
    @Entry fileprivate var inSheet = false

    /// The size of the court behind the screen, edge to edge. Zero when it has no lines: in a sheet, and at the accessibility
    /// text sizes, where white titles are wide enough to run over a white line.
    @Entry fileprivate var courtSize = CGSize.zero
}

extension View {
    func courtText() -> some View { modifier(CourtText()) }

    /// Puts a screen of a `CourtStack` on the court. When it scrolls, the navigation bar takes the court's colour.
    func onCourt() -> some View { modifier(OnCourt()) }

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

private struct OnCourt: ViewModifier {
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme
    @Environment(\.inSheet) private var inSheet

    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background { if !inSheet { Court() } }
            .scrollEdgeEffectStyle(.soft, for: .top)
            // Solid under the bar's title: through the glass alone, the rows would mix with its text.
            .toolbarBackground(inSheet ? theme.sheet(scheme) : theme.court(scheme), for: .navigationBar)
    }
}

import SwiftUI

/// The background of every screen: the court seen from above, still, with two of its lines running off the edges.
struct Court: View {
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        theme.court(scheme)
            .overlay { if lines { CourtLines().fill(.white.opacity(0.3)) } }
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }

    /// Off at the accessibility text sizes, where white titles are wide enough to run over a white line.
    private var lines: Bool { !typeSize.isAccessibilitySize }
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
}

/// A list of frosted cards on the court. Titles above the cards sit on the court itself: see `CourtHeader`.
struct CourtList<Content: View>: View {
    @Environment(\.theme) private var theme
    @ViewBuilder let content: Content

    var body: some View {
        List {
            Group { content }
                .tint(theme.accent)
                .environment(\.colorScheme, .dark)
                .listRowSeparatorTint(.white.opacity(0.2))
                .listRowBackground(Frost())
        }
        .onCourt()
    }
}

/// Frosted glass behind the rows of a card. In dark mode the system's glass turns grey: a touch of the court keeps its colour.
struct Frost: View {
    /// The same colour without the blur, where there are too many cards for it.
    var flat = false
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme

    var body: some View {
        Rectangle()
            .fill(flat ? AnyShapeStyle(Color(white: 0.16).opacity(0.5)) : AnyShapeStyle(.ultraThinMaterial))
            .overlay { theme.court(scheme).opacity(0.35) }
            .overlay { Color.black.opacity(0.2) } // keeps second-level text at 4.5:1 on the lightest courts
            .environment(\.colorScheme, .dark)
    }
}

/// A section's title, written on the court.
struct CourtHeader: View {
    let title: String

    init(_ title: String) { self.title = title }
    init(_ title: LocalizedStringResource) { self.title = String(localized: title) }

    var body: some View {
        Text(title).font(.title3.bold()).foregroundStyle(.white).textCase(nil)
    }
}

/// A navigation stack on the court: its titles and the status bar are white, in light mode as in dark.
struct CourtStack<Content: View>: View {
    /// Opened as a sheet from another stack, which already hides the player's mode.
    var isSheet = false
    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.playerScheme) private var playerScheme
    @Environment(\.cardScheme) private var cardScheme
    @ViewBuilder let content: Content
    private var scheme: ColorScheme { playerScheme ?? systemScheme }

    var body: some View {
        NavigationStack { content }
            .tint(.primary) // the bars and the alerts; the cards of a `CourtList` have the accent
            .environment(\.colorScheme, .dark)
            .environment(\.cardScheme, isSheet ? cardScheme : scheme)
    }
}

extension EnvironmentValues {
    /// The player's light or dark mode, when an ancestor has already forced the whole tree dark (the tab bar).
    @Entry var playerScheme: ColorScheme? = nil

    /// The player's light or dark mode, which `CourtStack` hides from the bars and `onCourt` gives back to the screen.
    @Entry fileprivate var cardScheme = ColorScheme.light
}

extension View {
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

    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background(Court())
            .toolbarBackground(theme.court(scheme), for: .navigationBar)
    }
}

import SwiftUI

/// The background of every screen: the court seen from above, still, with two of its lines running off the edges.
struct Court: View {
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        theme.court(scheme)
            .overlay { if lines { CourtLines().fill(.white.opacity(scheme == .dark ? 0.3 : 0.9)) } }
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }

    /// Off at the accessibility text sizes, where white titles are wide enough to run over a white line.
    private var lines: Bool {
        #if DEBUG
        // Launch argument "-court plain": the surface alone, for comparison.
        if UserDefaults.standard.string(forKey: "court") == "plain" { return false }
        #endif
        return !typeSize.isAccessibilitySize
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
}

/// A list of frosted cards on the court. Titles above the cards sit on the court itself: see `CourtHeader`.
struct CourtList<Content: View>: View {
    @Environment(\.cardScheme) private var scheme
    @ViewBuilder let content: Content

    var body: some View {
        List {
            Group { content }
                .environment(\.colorScheme, scheme)
                .listRowSeparatorTint(scheme == .dark ? .white.opacity(0.2) : .black.opacity(0.12))
                .listRowBackground(Frost())
        }
        .onCourt()
    }
}

/// Frosted glass behind the rows of a card. In dark mode the system's glass turns grey: a touch of the court keeps its colour.
private struct Frost: View {
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme

    var body: some View {
        Rectangle()
            .fill(scheme == .dark ? .ultraThinMaterial : .regularMaterial)
            .overlay { if scheme == .dark { theme.court(.light).opacity(0.35) } }
            .environment(\.colorScheme, scheme)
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
    @Environment(\.colorScheme) private var scheme
    @Environment(\.theme) private var theme
    @ViewBuilder let content: Content

    var body: some View {
        NavigationStack { content }
            .tint(theme.accent)
            .environment(\.colorScheme, .dark)
            .environment(\.cardScheme, scheme)
    }
}

private extension EnvironmentValues {
    /// The player's light or dark mode, which `CourtStack` hides from the bars and `onCourt` gives back to the screen.
    @Entry var cardScheme = ColorScheme.light
}

extension View {
    /// Puts a screen of a `CourtStack` on the court. When it scrolls, the navigation bar takes the court's colour.
    func onCourt() -> some View { modifier(OnCourt()) }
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

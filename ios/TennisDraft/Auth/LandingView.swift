import SwiftUI

/// Signed out: the stadium of the opening, the name, one line, and the two ways in.
struct LandingView: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(Opening.self) private var opening
    /// Not under the page of a form.
    @State private var onTop = false

    var body: some View {
        VStack(spacing: Space.item) {
            UprightStadium(court: theme.id, clock: opening.clock, still: reduceMotion, paused: !opening.done || !onTop)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { opening.landing = $0 }
                .opacity(opening.done ? 1 : 0) // until then the opening's own stadium comes to this place
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Wordmark().frame(maxWidth: 230).accessibilityAddTraits(.isHeader)
            Text(.landingTagline)
                .font(.title3)
                .multilineTextAlignment(.center)
                .padding(.bottom, 8)
            GlassEffectContainer {
                VStack(spacing: Space.item) {
                    NavigationLink { LoginView(mode: .signUp) } label: { Text(.loginSwitchToSignup) }.buttonStyle(.primary)
                    NavigationLink { LoginView(mode: .signIn) } label: { Text(.loginSignIn) }.buttonStyle(.secondary)
                }
            }
        }
        .foregroundStyle(.white)
        .padding()
        .background(Court())
        .toolbarVisibility(.hidden, for: .navigationBar)
        .trackScreen("landing")
        .onAppear { onTop = true }
        .onDisappear { onTop = false }
    }
}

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
            UprightStadium(court: theme.id, clock: opening.clock, still: reduceMotion, paused: !opening.landed || !onTop)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { opening.stadium = $0 }
                .opacity(opening.landed ? 1 : 0) // until then the opening's own comes to this place, and its logo
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Wordmark().frame(maxWidth: 230).accessibilityAddTraits(.isHeader)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { opening.logo = $0 }
                .opacity(opening.landed ? 1 : 0)
            Text(.landingTagline)
                .font(.title3)
                .multilineTextAlignment(.center)
                .padding(.bottom, 8)
                .rising(0, opening.arrived)
            GlassEffectContainer {
                VStack(spacing: Space.item) {
                    NavigationLink { LoginView(mode: .signUp) } label: { Text(.loginSwitchToSignup) }.buttonStyle(.primary)
                    NavigationLink { LoginView(mode: .signIn) } label: { Text(.loginSignIn) }.buttonStyle(.secondary)
                }
            }
            .rising(1, opening.arrived)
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

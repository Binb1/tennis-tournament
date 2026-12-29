import SwiftUI

/// Signed out: the stadium with the name on its court, one line, and the two ways in.
struct LandingView: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(Opening.self) private var opening
    @State private var wave: Stadium.Wave?

    var body: some View {
        VStack(spacing: Space.item) {
            Stadium(wave: wave)
                .accessibilityAddTraits(.isHeader)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { opening.landing = $0 }
                .opacity(opening.done ? 1 : 0) // until then the opening's own stadium comes to this place
                .frame(maxWidth: .infinity, maxHeight: .infinity)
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
        .background(StadiumLook[theme.id].ground, ignoresSafeAreaEdges: .all)
        .toolbarVisibility(.hidden, for: .navigationBar)
        .trackScreen("landing")
        // The crowd does a wave now and then.
        .task(id: reduceMotion) {
            while !reduceMotion, (try? await Task.sleep(for: .seconds(8))) != nil {
                wave = Stadium.Wave(start: .now, duration: 3.4)
                try? await Task.sleep(for: .seconds(3.4))
                wave = nil
            }
        }
    }
}

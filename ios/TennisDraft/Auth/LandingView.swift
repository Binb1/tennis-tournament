import SwiftUI

/// Signed out: the app mark, the name, one line, and the two ways in.
struct LandingView: View {
    var body: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(.ballMark).resizable().scaledToFit().frame(width: 96, height: 96).accessibilityHidden(true)
            Text(verbatim: "Tennis Draft")
                .font(Theme.brand(40))
                .accessibilityAddTraits(.isHeader)
            Text(.landingTagline)
                .font(.title3)
                .multilineTextAlignment(.center)
            Spacer()
            NavigationLink { LoginView(mode: .signUp) } label: { Text(.loginSwitchToSignup) }
                .buttonStyle(.primary)
            NavigationLink { LoginView(mode: .signIn) } label: {
                Text(.loginSignIn).bold().frame(maxWidth: .infinity)
            }
            .buttonStyle(.glass)
            .controlSize(.extraLarge)
        }
        .foregroundStyle(.white)
        .padding()
        .frame(maxWidth: .infinity)
        .environment(\.colorScheme, .dark) // glass that suits white text
        .onCourt()
        .trackScreen("landing")
    }
}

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
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Spacer()
            NavigationLink { LoginView(mode: .signUp) } label: {
                Text(.loginSwitchToSignup).bold().frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent)
            .controlSize(.extraLarge)
            NavigationLink { LoginView(mode: .signIn) } label: {
                Text(.loginSignIn).bold().frame(maxWidth: .infinity)
            }
            .buttonStyle(.glass)
            .controlSize(.extraLarge)
        }
        .padding()
        .frame(maxWidth: .infinity)
        .courtWash()
        .trackScreen("landing")
    }
}

import SwiftUI

/// Signed out: half a singles court seen from above (baseline, service line, net), like the website's landing.
/// The pitch is painted on the court, the three steps are on the scoreboard past the net.
struct LandingView: View {
    @Environment(\.theme) private var theme
    @State private var courtWidth: CGFloat = 340

    /// Half a singles court is 8.23 m wide and 11.885 m long; the service line is 5.485 m from the baseline.
    private var length: CGFloat { courtWidth * 11.885 / 8.23 }
    private let backCourt = 5.485 / 11.885

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                court
                scoreboard
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 20)
        }
        .defaultScrollAnchor(.center, for: .alignment)
        .scrollBounceBehavior(.basedOnSize)
        .background { CourtBackground(outside: true) }
        .foregroundStyle(theme.chalk)
        .wordmarkBar()
        .toolbar { NavigationLink(.landingLogin) { LoginView(mode: .signIn) } }
        .trackScreen("landing")
    }

    private var court: some View {
        VStack(spacing: 0) {
            Text(verbatim: "Tennis Draft")
                .font(Theme.brand(courtWidth / 7.4))
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, minHeight: length * backCourt)
                .overlay(alignment: .top) { ChalkLine(axis: .vertical).frame(height: 12) }
            ChalkLine()
            HStack(spacing: 0) {
                Text(.landingTagline)
                    .fontWeight(.medium)
                    .multilineTextAlignment(.center)
                    .padding(12)
                    .frame(maxWidth: .infinity)
                ChalkLine(axis: .vertical)
                NavigationLink { LoginView(mode: .signUp) } label: {
                    VStack(spacing: 6) {
                        Text(.landingJoin).bold().multilineTextAlignment(.center)
                        Image(systemName: "arrow.right").bold().accessibilityHidden(true)
                    }
                    .foregroundStyle(theme.buttonInk)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.roundedRectangle(radius: 20))
                .tint(theme.chalk)
                .padding(12)
                .frame(maxWidth: .infinity)
            }
            .frame(minHeight: length * (1 - backCourt))
        }
        .background { if theme.id != .wimbledon { CourtSurface(color: theme.court) } }
        .border(theme.chalk.opacity(0.92), width: 2)
        .overlay(alignment: .bottom) { Net().offset(y: 6) }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { courtWidth = $0 }
    }

    private var scoreboard: some View {
        HStack(alignment: .top, spacing: 0) {
            step("1", .landingStep1Title, .landingStep1Text)
            step("2", .landingStep2Title, .landingStep2Text)
            step("3", .landingStep3Title, .landingStep3Text)
        }
        .padding(.vertical, 14)
        .background(theme.board.background)
        .border(theme.board.edge, width: 2)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(.landingHowItWorks))
    }

    private func step(_ number: String, _ title: LocalizedStringResource, _ text: LocalizedStringResource) -> some View {
        VStack(spacing: 4) {
            Text(verbatim: number).microLabel().foregroundStyle(theme.board.label)
            Text(title)
                .font(theme.display(22, relativeTo: .title2))
                .textCase(theme.uppercase ? .uppercase : nil)
                .foregroundStyle(theme.board.digits)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(text).font(.caption).multilineTextAlignment(.center)
        }
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

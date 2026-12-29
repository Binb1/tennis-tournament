import SwiftUI

/// How the app opens, on a cold start only: the stadium fills up and does a wave while the app loads underneath.
/// Signed out, the camera then pulls back to the stadium of the welcome screen; signed in, the app fades in.
@Observable
final class Opening {
    fileprivate(set) var done = false
    /// Where the welcome screen has its own stadium.
    var landing: CGRect?
}

extension View {
    /// Plays the opening over the app. It stays a little longer when the app is not `ready` (who is signed in is not known yet).
    func opening(ready: Bool) -> some View { modifier(OpeningModifier(ready: ready)) }
}

private struct OpeningModifier: ViewModifier {
    let ready: Bool
    @State private var opening = Opening()

    func body(content: Content) -> some View {
        content
            .environment(opening)
            .accessibilityHidden(!opening.done)
            .overlay { if !opening.done { OpeningView(opening: opening, ready: ready) } }
    }
}

private struct OpeningView: View {
    let opening: Opening
    let ready: Bool
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var clock = Stadium.Clock()
    @State private var appeared = false
    @State private var played = false
    @State private var settled = false
    @State private var leaving = false
    /// Where the stadium goes as the opening leaves; nil: it fades out.
    @State private var landing: CGRect?
    private let start = Date(timeIntervalSinceReferenceDate: 0) // on `clock`

    var body: some View {
        GeometryReader { proxy in
            // The board is as tall as the screen: on every iPhone the court is whole, and the stands reach the sides.
            let scale = proxy.size.height / 844
            let size = CGSize(width: Stadium.board.width * scale, height: Stadium.board.height * scale)
            let moving = !reduceMotion && !played
            Stadium(arrival: moving ? start : nil, wave: moving ? Stadium.Wave(start: start + 0.7, duration: 0.85) : nil, clock: clock)
                .frame(width: size.width, height: size.height)
                .scaleEffect(landing.map { $0.width / size.width } ?? (leaving && !reduceMotion ? 1.1 : 1))
                .position(landing.map { CGPoint(x: $0.midX, y: $0.midY) } ?? CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2))
                .opacity(!appeared || (leaving && landing == nil) ? 0 : 1)
        }
        // From the launch screen's green, the ground of the clay stadium, to this court's ground.
        .background { StadiumColors[appeared ? theme.id : .clay].ground.opacity(leaving ? 0 : 1) }
        .ignoresSafeArea()
        .contentShape(.rect)
        .onTapGesture { leave() }
        .onOpenURL { _ in leave() }
        .task(id: ready) {
            guard ready else { return }
            try? await Task.sleep(for: .seconds(0.2)) // the screen underneath takes its place
            settled = true
        }
        .onChange(of: played && settled) { leave() }
        .task {
            withAnimation(.easeOut(duration: 0.2)) { appeared = true }
            if reduceMotion {
                try? await Task.sleep(for: .seconds(0.9))
            } else {
                let limit = Date.now + 4 // a slow phone is never held longer
                while clock.now < start + 1.6, .now < limit, (try? await Task.sleep(for: .milliseconds(20))) != nil {}
            }
            played = true
        }
    }

    private func leave() {
        guard !leaving else { return }
        landing = reduceMotion ? nil : opening.landing
        withAnimation(.smooth(duration: 0.4)) { leaving = true } completion: { opening.done = true }
    }
}

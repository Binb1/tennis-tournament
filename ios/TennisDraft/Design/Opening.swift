import SwiftUI

/// How the app opens, on a cold start only: we come down over a stadium, which turns into place, and everyone in it jumps up while
/// the app loads underneath. Signed out, it then goes to its place on the welcome screen; on a first launch, to the first stadium of
/// `IntroView`; signed in, we go on down to the court and the app fades in.
@Observable
final class Opening {
    fileprivate(set) var done = false
    /// What is underneath comes in with the same movement.
    fileprivate(set) var leaving = false
    /// Where the welcome screen has its own stadium.
    var landing: CGRect?
    /// It is another picture of the stadium: the opening's fades into it.
    fileprivate var fades = false
    /// The time of the crowd, which goes on in the welcome screen.
    let clock = UprightStadium.Clock()

    func land(in picture: CGRect) { (landing, fades) = (picture.insetBy(dx: picture.width * 0.24, dy: 0), true) }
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
    /// The lights are on: the stadium is there and comes to its place.
    @State private var appeared = false
    @State private var played = false
    @State private var settled = false
    private var leaving: Bool { opening.leaving }
    /// Where the stadium goes as the opening leaves; nil: it fades out.
    @State private var landing: CGRect?

    var body: some View {
        GeometryReader { screen in
            let away = !appeared && !reduceMotion, size = screen.size
            // From one side of the screen to the other.
            UprightStadium(court: theme.id, clock: opening.clock, still: reduceMotion)
                .frame(width: size.width, height: size.height)
                .scaleEffect(landing.map { $0.width / size.width } ?? (leaving && !reduceMotion ? 1.35 : away ? 0.78 : 1))
                .rotationEffect(.degrees(away ? -24 : 0))
                .position(landing.map { CGPoint(x: $0.midX, y: $0.midY) } ?? CGPoint(x: size.width / 2, y: size.height / 2))
                .opacity(leaving && (landing == nil || opening.fades) ? 0 : 1)
                .overlay { StadiumLook.ink.opacity(appeared ? 0 : 1) } // as the launch screen; then the lights come on
        }
        .background { Court().opacity(leaving ? 0 : 1) }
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
            let limit = Date.now + 4 // a slow phone is never held longer
            await UprightPictures.picture(UprightStadium.file(theme.id).name)
            withAnimation(reduceMotion ? .easeOut(duration: 0.25) : .spring(duration: 0.9, bounce: 0.12)) { appeared = true }
            if reduceMotion {
                try? await Task.sleep(for: .seconds(0.9))
            } else {
                while opening.clock.now < 1.6, .now < limit, (try? await Task.sleep(for: .milliseconds(20))) != nil {}
            }
            played = true
        }
    }

    private func leave() {
        guard !leaving else { return }
        landing = reduceMotion ? nil : opening.landing
        withAnimation(.smooth(duration: 0.4)) { opening.leaving = true } completion: {
            opening.done = true
            UprightPictures.forget()
        }
    }
}

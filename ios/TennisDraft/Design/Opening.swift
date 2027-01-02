import SwiftUI

/// How the app opens, on a cold start only: we dive into a full stadium until the lines of its court fill the phone; they become the frame
/// of the logo, the net its bar, and the two words come out of it. Signed out, the logo then turns into its place on the welcome screen,
/// under the same stadium; else the app, or the introduction of a first launch, comes in through it.
@Observable
final class Opening {
    /// Playing; the words of the welcome screen come around the logo; the opening fades out; it has left.
    fileprivate enum Stage { case playing, landing, leaving, done }
    fileprivate var stage = Stage.playing

    /// What is underneath comes in.
    var arrived: Bool { stage != .playing }
    /// The welcome screen shows its own stadium and its own logo: until then they are the opening's.
    var landed: Bool { stage == .leaving || stage == .done }
    var done: Bool { stage == .done }
    /// Until the logo is still. What is heavy to put on the screen waits for it, or the flight would stop for a moment.
    fileprivate(set) var flying = true
    /// Where they are on the welcome screen.
    var stadium: CGRect?
    var logo: CGRect?
    /// The time of the opening and of its crowd, which goes on in the welcome screen.
    let clock = UprightStadium.Clock()
}

extension View {
    /// Plays the opening over the app. It waits when the app is not `ready` (who is signed in is not known yet).
    func opening(ready: Bool) -> some View { modifier(OpeningModifier(ready: ready)) }

    /// Comes up into its place as the opening leaves, one after the other.
    func rising(_ order: Double, _ arrived: Bool) -> some View { modifier(Rising(order: order, arrived: arrived)) }
}

private struct OpeningModifier: ViewModifier {
    let ready: Bool
    @State private var opening = Opening()

    func body(content: Content) -> some View {
        content
            .environment(opening)
            .accessibilityHidden(!opening.done)
            .overlay { if !opening.done { OpeningView(opening: opening, ready: ready).accessibilityHidden(true) } }
    }
}

private struct OpeningView: View {
    let opening: Opening
    let ready: Bool
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var stadium: Stadium?
    @State private var settled = false
    /// The lines are the logo.
    @State private var locked = false
    private var leaving: Bool { opening.stage == .leaving }

    var body: some View {
        GeometryReader { safe in
            let size = CGSize(width: safe.size.width, height: safe.size.height + safe.safeAreaInsets.top + safe.safeAreaInsets.bottom)
            ZStack {
                if reduceMotion {
                    let place = opening.logo ?? CGRect(x: size.width / 2 - 130, y: size.height / 2 - 45, width: 260, height: 90)
                    Wordmark().frame(width: place.width).position(x: place.midX, y: place.midY)
                    StadiumLook.ink.opacity(locked ? 0 : 1)
                } else if let stadium {
                    TimelineView(.animation) { frame in
                        let flight = Flight(at: opening.clock.tick(frame.date), size: size, top: safe.safeAreaInsets.top, landing: opening.logo)
                        scene(flight, stadium)
                    }
                } else {
                    StadiumLook.ink // as the launch screen
                }
            }
            .frame(width: size.width, height: size.height)
            .ignoresSafeArea()
        }
        .foregroundStyle(.white)
        .background { if opening.stage != .landing { Court() } } // the welcome screen has the same: its words come through
        .scaleEffect(leaving && !reduceMotion ? 1.12 : 1)
        .opacity(leaving ? 0 : 1)
        .contentShape(.rect)
        .onTapGesture { leave() }
        .onOpenURL { _ in leave() }
        .sensoryFeedback(.impact(weight: .light), trigger: locked) { _, _ in !reduceMotion }
        .task(id: ready) {
            guard ready else { return }
            try? await Task.sleep(for: .seconds(0.2)) // the screen underneath takes its place
            settled = true
        }
        .task { await reduceMotion ? rest() : play() }
    }

    @ViewBuilder private func scene(_ flight: Flight, _ stadium: Stadium) -> some View {
        if flight.shot.opacity > 0 { StadiumView(stadium: stadium, shot: flight.shot) }
        if flight.landed > 0, let place = opening.stadium {
            UprightStadium(court: theme.id, clock: opening.clock)
                .frame(width: place.width, height: place.height)
                .scaleEffect(1.22 - 0.22 * flight.settled)
                .position(x: place.midX, y: place.midY)
                .opacity(flight.landed)
        }
        FlyingLogo(width: flight.width, words: flight.words).rotationEffect(.radians(flight.turn - .pi / 2)).position(flight.middle).opacity(flight.shot.bare ? 1 : 0)
        StadiumLook.ink.opacity(1 - smooth(0, 0.14, flight.time))
    }

    private func play() async {
        let clock = opening.clock, limit = Date.now + 4 // a slow phone is never held longer
        func reach(_ time: Double, before limit: Date) async {
            while clock.now < time, .now < limit, (try? await Task.sleep(for: .milliseconds(8))) != nil {}
        }
        clock.limit = Flight.turning
        Task { stadium = await UprightStadiums.stadium(theme.id) }
        await reach(Flight.lock, before: limit)
        if clock.now >= Flight.lock { locked = true }
        await reach(Flight.still, before: limit)
        opening.flying = false
        await reach(Flight.read, before: limit)
        while !settled, (try? await Task.sleep(for: .milliseconds(20))) != nil {}
        guard clock.now >= Flight.read, opening.logo != nil, opening.stadium != nil else { return leave() }
        clock.limit = .infinity
        await reach(Flight.landing, before: .now + 1)
        guard opening.stage == .playing else { return }
        opening.stage = .landing
        await reach(Flight.end, before: .now + 1)
        if opening.stage == .landing { finish() }
    }

    /// Reduce Motion: the logo alone, then the app.
    private func rest() async {
        opening.flying = false
        while !settled, (try? await Task.sleep(for: .milliseconds(20))) != nil {}
        withAnimation(.easeOut(duration: 0.25)) { locked = true }
        try? await Task.sleep(for: .seconds(1))
        leave()
    }

    private func leave() {
        guard !opening.landed else { return }
        if opening.flying { // skipped: what waited takes its place first, or the fade would stop
            opening.flying = false
            Task { try? await Task.sleep(for: .seconds(0.06)); leave() }
            return
        }
        withAnimation(.smooth(duration: 0.38)) { opening.stage = .leaving } completion: { finish() }
    }

    private func finish() {
        opening.stage = .done
        UprightStadiums.forget()
    }
}

/// Where everything is at a moment of the opening.
private struct Flight {
    /// The lines are the logo; its words are in place; it has been read; it starts to turn; the words of the welcome screen come; all is in place.
    static let lock = 1.3, still = 1.5, read = 1.62, turning = 1.72, landing = 1.9, end = 2.4

    let time: Double
    let shot: StadiumShot
    /// The logo: how wide, how far each word has come out of the net, its turn, its middle.
    let width: Double, words: (left: Double, right: Double), turn: Double, middle: CGPoint
    /// The stadium of the welcome screen: how much it is there, how near it is to its size.
    let landed, settled: Double

    init(at t: Double, size: CGSize, top: Double, landing: CGRect?) {
        typealias Court = Stadium.Court
        typealias Logo = Stadium.Logo
        // The court and the logo are as high as the screen, but for the island.
        let long = (size.height - 2 * max(28, top + 8)) * 2 * Logo.half.width / Logo.size.width
        let lens = 1 / tan(31 * Double.pi / 180), low = Court.half.length * Court.larger * size.height * lens / long
        let zoom = { (t: Double) in 1 - 0.035 * smooth(1, Self.turning, t) }
        let high = { (t: Double) in
            let x = ramp(0.02, 1, t), fall = x < 0.7 ? 0.8 * pow(x / 0.7, 1.6) : 0.8 + 0.2 * easeOut((x - 0.7) / 0.3, 2.6)
            return 132 * pow(low / 132, fall) * zoom(t)
        }
        let roll = { (t: Double) in 40 * Double.pi / 180 * (1 - smooth(0, 0.92, t)) }
        let away = inOut(ramp(Self.turning, 2.16, t)), full = long * Logo.size.width / (2 * Logo.half.width) / zoom(t)
        let place = landing ?? CGRect(x: size.width / 2, y: size.height / 2, width: full, height: 0)
        let hit = smooth(1.28, 1.34, t) * (1 - smooth(1.36, 1.72, t)) // one breath of light as the words land

        time = t
        (width, turn) = (full * pow(place.width / full, away), away * .pi / 2)
        middle = CGPoint(x: size.width / 2 + (place.midX - size.width / 2) * away, y: size.height / 2 + (place.midY - size.height / 2) * away)
        words = (easeOut(ramp(1.26, 1.5, t), 4), easeOut(ramp(1.32, 1.56, t), 4))
        (landed, settled) = (smooth(1.9, 2.2, t), easeOut(ramp(1.9, 2.36, t), 3))

        var shot = StadiumShot(high: high(t) / pow(place.width / full, away * 0.55), lens: lens, turn: roll(t) + turn, time: t, cheer: t - 0.36)
        shot.shift = CGPoint(x: (2 * place.midX / size.width - 1) * away, y: (1 - 2 * place.midY / size.height) * away)
        (shot.logo, shot.bare) = (inOut(ramp(1, Self.lock, t)), t > Self.lock)
        shot.lines = (1 - smooth(0.98, 1.16, t), 1 - smooth(0.98, 1.2, t))
        (shot.speed, shot.spin) = (min(0.03, max(0, 0.6 * log(high(t - 0.016) / high(t)))), 0.2 * (roll(t) - roll(t - 0.016)))
        (shot.glow, shot.light, shot.opacity) = (0.5 + 0.5 * hit, smooth(-0.05, 0.18, t) * (1 + 0.18 * hit), 1 - smooth(1.74, 2.1, t))
        self.shot = shot
    }
}

/// The logo whose two words come out of the net.
private struct FlyingLogo: View {
    let width: Double
    let words: (left: Double, right: Double)

    var body: some View {
        // In the units of the logo: what is inside of its frame, on each side of the net.
        let unit = width / 600, height = 208 * unit
        let left = CGRect(x: 13.5 * unit, y: 28.5 * unit, width: 279.75 * unit, height: 151 * unit), right = left.offsetBy(dx: 293.25 * unit, dy: 0)
        ZStack {
            if words.right == 1 {
                Wordmark()
            } else {
                Wordmark().mask { Path { $0.addRect(CGRect(x: 0, y: 0, width: width, height: height)); $0.addRect(left); $0.addRect(right) }.fill(style: FillStyle(eoFill: true)) }
                word(in: left, away: (1 - words.left) * 290 * unit)
                word(in: right, away: (words.right - 1) * 290 * unit)
            }
        }
        .frame(width: width, height: height)
    }

    private func word(in side: CGRect, away: Double) -> some View {
        Wordmark().mask { Path(side) }.offset(x: away).mask { Path(side) }
    }
}

private struct Rising: ViewModifier {
    let order: Double
    let arrived: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(arrived ? 1 : 0)
            .offset(y: arrived || reduceMotion ? 0 : 24)
            .animation(.smooth(duration: 0.5).delay(0.08 * order), value: arrived)
    }
}

// MARK: - Time

private func ramp(_ from: Double, _ to: Double, _ t: Double) -> Double { min(1, max(0, (t - from) / (to - from))) }
private func smooth(_ from: Double, _ to: Double, _ t: Double) -> Double { let x = ramp(from, to, t); return x * x * (3 - 2 * x) }
private func easeOut(_ x: Double, _ power: Double) -> Double { 1 - pow(max(0, 1 - x), power) }
private func inOut(_ x: Double) -> Double { x < 0.5 ? 4 * x * x * x : 1 - pow(2 - 2 * x, 3) / 2 }

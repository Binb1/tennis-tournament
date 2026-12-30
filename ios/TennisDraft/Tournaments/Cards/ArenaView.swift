#if DEBUG
import SwiftUI

/// Where the arena is in its card, for the card and for the top of the page it opens.
struct ArenaPlace: Equatable {
    let arena: Arena
    let points, degrees: Double
    /// The centre of the court: from the right edge of the card (or from its middle), and from its top.
    let x: Double
    var y: Double
    var fromMiddle = false
    /// Cut by the edges of the card, or whole and over them.
    var cut = false

    /// What the turned arena takes, on each side of its centre.
    var reach: CGSize { Self.reach(arena, points, degrees) }

    static func reach(_ arena: Arena, _ points: Double, _ degrees: Double) -> CGSize {
        let turn = degrees * .pi / 180, half = arena.half
        // A little less than the box: the corners are never square to it.
        return CGSize(
            width: (abs(cos(turn)) * half.width * 0.8 + abs(sin(turn)) * half.height) * points,
            height: (abs(sin(turn)) * half.width + abs(cos(turn)) * half.height * 0.8) * points
        )
    }
}

/// An arena in its place, with its crowd when it is being played. Put it in a layer as wide as the card.
struct ArenaView: View {
    let place: ArenaPlace
    /// Moved to another place for now: the same picture, never drawn again.
    var from: ArenaPlace?
    /// The seats are taken.
    var full = false
    /// The crowd does a wave now and then.
    var lively = false
    @Environment(\.cardScheme) private var scheme

    var body: some View {
        GeometryReader { card in
            let part = part(card.size.width), centre = centre(place, card.size.width), start = from.map { self.centre($0, card.size.width) } ?? centre
            let court = UnitPoint(x: -part.minX / part.width, y: -part.minY / part.height)
            ZStack {
                ArenaLayer(picture: picture(.stadium, part))
                Crowd(picture: { picture($0, part) }, full: full, lively: lively)
            }
            .frame(width: part.width, height: part.height)
            .scaleEffect((from?.points ?? place.points) / place.points, anchor: court)
            .rotationEffect(.degrees((from?.degrees ?? place.degrees) - place.degrees), anchor: court)
            .position(x: start.x + part.midX, y: start.y + part.midY)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func centre(_ place: ArenaPlace, _ width: Double) -> CGPoint {
        CGPoint(x: place.fromMiddle ? width / 2 : width - place.x, y: place.y)
    }

    private func picture(_ layer: ArenaPicture.Layer, _ part: CGRect) -> ArenaPicture {
        ArenaPicture(arena: place.arena, night: scheme == .dark, layer: layer, points: place.points, degrees: place.degrees, part: part)
    }

    /// What there is to draw: nothing beyond the edges that cut it.
    private func part(_ width: Double) -> CGRect {
        let reach = place.reach, half = (place.arena.half.width + place.arena.half.height) * place.points, edge = 10 + 24 * place.points
        var box = CGRect(x: -min(half, reach.width * 1.12) - edge, y: -min(half, reach.height * 1.12) - edge, width: 0, height: 0)
        box.size = CGSize(width: -2 * box.minX, height: -2 * box.minY)
        if place.cut {
            let left = place.fromMiddle ? -width / 2 : -.infinity, right = place.fromMiddle ? width / 2 : place.x
            let minX = max(box.minX, left), minY = max(box.minY, -place.y)
            box = CGRect(x: minX, y: minY, width: min(box.maxX, right) - minX, height: box.maxY - minY)
        }
        return box.integral
    }
}

/// A picture, or nothing for the moment it takes to draw it.
private struct ArenaLayer: View {
    let picture: ArenaPicture
    @State private var drawn: UIImage?

    var body: some View {
        let image = ArenaPictures.ready(picture) ?? drawn
        ZStack { if let image { Image(uiImage: image).resizable().transition(.opacity) } }
            .task(id: picture) {
                guard ArenaPictures.ready(picture) == nil else { return }
                let image = await ArenaPictures.image(picture)
                withAnimation(.easeOut(duration: 0.2)) { drawn = image }
            }
    }
}

/// The people. They come in all around the bowl when it goes live; now and then a wave goes round.
private struct Crowd: View {
    let picture: (ArenaPicture.Layer) -> ArenaPicture
    let full: Bool
    let lively: Bool
    @State private var wave = 0.0
    @State private var waving = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            // Coming in, seat after seat; with Reduce Motion, all at once.
            if full {
                ArenaLayer(picture: picture(.crowd)).transition(reduceMotion ? .opacity : AnyTransition(ComingIn()))
            }
            if waving {
                ArenaLayer(picture: picture(.standing)).mask { Crest().rotationEffect(.degrees(360 * wave)) }
            }
        }
        .task(id: full && lively && !reduceMotion) {
            guard full, lively, !reduceMotion else { waving = false; return }
            try? await Task.sleep(for: .seconds(2.5))
            while !Task.isCancelled {
                _ = await ArenaPictures.image(picture(.standing))
                wave = 0
                waving = true
                withAnimation(.linear(duration: 4)) { wave = 1 } completion: { waving = false }
                try? await Task.sleep(for: .seconds(.random(in: 11...16)))
            }
        }
    }
}

/// The part of the bowl on its feet: a soft slice of the circle, starting out of sight of its own end.
private struct Crest: View {
    var body: some View {
        GeometryReader { box in
            let side = 2 * hypot(box.size.width, box.size.height)
            AngularGradient(stops: [
                .init(color: .clear, location: 0), .init(color: .white, location: 0.05), .init(color: .white, location: 0.09), .init(color: .clear, location: 0.15), .init(color: .clear, location: 1),
            ], center: .center)
            .frame(width: side, height: side)
            .position(x: box.size.width / 2, y: box.size.height / 2)
        }
    }
}

private struct ComingIn: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        content.mask { Slice(turn: phase == .willAppear ? 0 : 1) }.opacity(phase == .didDisappear ? 0 : 1)
    }
}

/// From the top, clockwise.
private nonisolated struct Slice: Shape {
    var turn: Double
    var animatableData: Double { get { turn } set { turn = newValue } }

    func path(in rect: CGRect) -> Path {
        if turn >= 1 { return Path(rect) }
        return Path { path in
            path.move(to: CGPoint(x: rect.midX, y: rect.midY))
            path.addArc(center: CGPoint(x: rect.midX, y: rect.midY), radius: rect.width + rect.height, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * turn), clockwise: false)
        }
    }
}

// MARK: - Under the finger

extension EnvironmentValues {
    @Entry var cardPressed = false
}

/// The card goes down under the finger, and its stadium comes up.
struct ArenaPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed && !reduceMotion
        configuration.label
            .environment(\.cardPressed, pressed)
            .scaleEffect(pressed ? 0.97 : 1)
            .brightness(configuration.isPressed && reduceMotion ? -0.06 : 0)
            .animation(.snappy(duration: 0.24, extraBounce: 0.12), value: configuration.isPressed)
    }
}

// MARK: - What changed since the last look

/// Whether the crowd is in and the lights are on, as last seen on this phone: a card that comes on screen starts from
/// there, and moves to how it is now.
struct ArenaMood: Equatable {
    var full: Bool
    var dark: Bool

    private static let key = "cards.moods"

    static func seen(_ id: UUID) -> ArenaMood? {
        (UserDefaults.standard.dictionary(forKey: key)?[id.uuidString] as? Int).map { ArenaMood(full: $0 & 1 > 0, dark: $0 & 2 > 0) }
    }

    func remember(_ id: UUID) {
        var all = UserDefaults.standard.dictionary(forKey: Self.key) ?? [:]
        let value = (full ? 1 : 0) + (dark ? 2 : 0)
        if all[id.uuidString] as? Int == value { return }
        all[id.uuidString] = value
        UserDefaults.standard.set(all, forKey: Self.key)
    }
}

// MARK: - The top of a tournament's page

extension EnvironmentValues {
    /// The arena of the card this page was opened from: it is at the top of the page, at the same place.
    @Entry var pageArena: ArenaScene?
    /// How far down a page's title starts, under the bars.
    @Entry var headerTop: CGFloat = 34
    @Entry var openedFrom = ArenaCard.Size.regular
    /// The lights are down there; nil when no card says it.
    @Entry var openedOver: Bool?
    /// The list of the whole year.
    @Entry var longPage = false
}

extension View {
    /// The page opened from a card has the card's arena at its top.
    @ViewBuilder func arenaPage(_ tournament: Tournament) -> some View {
        if let variant = CardVariant.current { modifier(ArenaPage(tournament: tournament, variant: variant)) } else { self }
    }
}

private struct ArenaPage: ViewModifier {
    let tournament: Tournament
    let variant: CardVariant
    @Environment(\.openedFrom) private var opened
    @Environment(\.openedOver) private var over

    func body(content: Content) -> some View {
        let place = ArenaPlace.page(tournament, variant)
        var card = ArenaPlace.of(tournament, variant, opened)
        card.y += card.over
        return content
            .environment(\.pageArena, ArenaScene(place: place, card: card, full: tournament.status == .live, dark: over ?? (tournament.status == .finished)))
            // The title is just under it.
            .environment(\.headerTop, max(34, (place.y + place.reach.height) * 1.087 - 106))
    }
}

struct ArenaScene: Equatable {
    let place: ArenaPlace
    /// Where it was in the card.
    let card: ArenaPlace
    let full: Bool
    let dark: Bool
}

/// The card again, as wide as the screen: its colour down to the wall, and its arena.
struct ArenaHeader: View {
    let scene: ArenaScene
    /// Where the wall is, at the right edge of the screen.
    let wall: CGFloat
    /// It starts where it was in the card, and comes to its place while the page opens.
    @State private var landed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme

    var body: some View {
        GeometryReader { page in
            let width = page.size.width, fall = width * tan(14 * .pi / 180), grow = width / (width - 2 * Space.card)
            ZStack(alignment: .topLeading) {
                theme.wall(scheme).clipShape(Ground(wall: wall + 36, fall: fall))
                (CardVariant.current?.isClean == true ? theme.ground(scheme) : theme.court(scheme)).clipShape(Ground(wall: wall, fall: fall))
                ArenaView(place: scene.place, from: landed || reduceMotion ? nil : scene.card, full: scene.full, lively: scene.full)
                    .frame(width: width - 2 * Space.card, height: 300)
                    .scaleEffect(grow, anchor: .topLeading)
            }
            .colorMultiply(Color(white: scene.dark ? 0.58 : 1))
            .onAppear { land() }
            // On the way back it goes to its card first: there is only one of it while the page fades.
            .background { Leaving(leaves: { withAnimation(.easeOut(duration: 0.04)) { landed = false } }, stays: land) }
        }
    }

    private func land() { withAnimation(.spring(duration: 0.7, bounce: 0.12)) { landed = true } }

    private nonisolated struct Ground: Shape {
        let wall, fall: Double

        func path(in rect: CGRect) -> Path {
            Path { path in
                path.addLines([CGPoint(x: 0, y: 0), CGPoint(x: rect.maxX, y: 0), CGPoint(x: rect.maxX, y: wall), CGPoint(x: 0, y: wall + fall)])
                path.closeSubpath()
            }
        }
    }
}

/// Tells when the page starts to close, by its button or under the finger, and when it stays after all.
private struct Leaving: UIViewControllerRepresentable {
    let leaves: () -> Void
    let stays: () -> Void

    func makeUIViewController(context: Context) -> Controller { Controller() }
    func updateUIViewController(_ controller: Controller, context: Context) { (controller.leaves, controller.stays) = (leaves, stays) }

    final class Controller: UIViewController {
        var leaves = {}, stays = {}
        private var left = false

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            // Another tab or a page over this one is not leaving.
            let page = sequence(first: self as UIViewController, next: \.parent).first { $0.parent is UINavigationController }
            guard !left, let page, (page.parent as? UINavigationController)?.viewControllers.contains(page) == false else { return }
            left = true
            leaves()
        }

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            if left { (left, _) = (false, stays()) }
        }
    }
}
#endif

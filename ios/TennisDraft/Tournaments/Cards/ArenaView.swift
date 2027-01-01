import SwiftUI

// MARK: - Its place

/// Where the arena is in its card, for the card and for the top of the page it opens.
struct ArenaPlace: Equatable {
    let arena: Arena
    let points, degrees: Double
    /// The centre of the court, or of the photo: from the right edge of the card (or from its middle), and from its top.
    let x: Double
    var y: Double
    var fromMiddle = false

    /// What the turned arena takes, on each side of its centre.
    var reach: CGSize { Self.reach(arena, points, degrees) }

    /// The same on a larger card.
    func grown(_ by: Double) -> ArenaPlace {
        ArenaPlace(arena: arena, points: points * by, degrees: degrees, x: x * by, y: y * by, fromMiddle: fromMiddle)
    }

    static func reach(_ arena: Arena, _ points: Double, _ degrees: Double) -> CGSize {
        if let photo = arena.photo { return CGSize(width: points / 2, height: photo.height * points / 2) }
        if let flat = arena.flat { return CGSize(width: flat.half.width * points, height: flat.half.height * points) }
        let turn = degrees * .pi / 180, half = arena.half
        // A little less than the box: the corners are never square to it.
        return CGSize(
            width: (abs(cos(turn)) * half.width * 0.8 + abs(sin(turn)) * half.height) * points,
            height: (abs(sin(turn)) * half.width + abs(cos(turn)) * half.height * 0.8) * points
        )
    }
}

extension ArenaPicture {
    /// The whole picture of a flat stadium, as large as in its place, in whole pixels; nil for the others.
    init?(flat place: ArenaPlace, scale: Double) {
        guard let flat = place.arena.flat else { return nil }
        let box = place.degrees == ArenaFlat.row ? flat.row : flat.large
        func whole(_ length: Double) -> Double { (length * place.points * scale).rounded() / scale }
        let part = CGRect(x: box.minX * place.points, y: box.minY * place.points, width: whole(box.width), height: whole(box.height))
        self.init(arena: place.arena, night: false, points: place.points, degrees: place.degrees, part: part, scale: scale)
    }
}

/// The place of each tournament's arena, on each kind of card and at the top of its page.
extension ArenaPlace {
    enum Size {
        /// In the list.
        case regular
        /// The next pick, with its countdown.
        case hero
        /// The big one of the Live tab.
        case live
    }

    /// The height of every small card, with a name on one line or on two. It grows with the text.
    static var cardHeight: CGFloat { UIFontMetrics(forTextStyle: .title1).scaledValue(for: 92) }

    /// How far the arena goes over the top edge of a large card. In a small one, it is inside.
    var over: CGFloat { fromMiddle ? 34 : 0 }
    /// Where the words start when the arena is above them.
    var wordsBelow: CGFloat { y + reach.height + 4 }

    static func of(_ tournament: Tournament, _ size: Size) -> ArenaPlace {
        if size == .live { return live(tournament) }
        let slam = tournament.category == .grandSlam
        // Over the words, in the middle: a Grand Slam, and the next pick.
        if slam || size == .hero { return middle(Arena(tournament), length: slam ? 236 : 224, photo: slam ? 276 : 262) }
        // Beside them, halfway up the card, and as large on every card. They all lie the same way, as seen from the same plane.
        let arena = Arena(tournament)
        if let photo = arena.photo {
            let points = min(width, height / photo.height)
            return ArenaPlace(arena: arena, points: points, degrees: 0, x: air + width / 2, y: cardHeight / 2 + (photo.height / 2 - photo.middle) * points)
        }
        let seen = seen(arena), box = arena.flat == nil ? CGSize(width: width, height: height) : flat
        let points = min(box.width / seen.width, box.height / seen.height)
        return ArenaPlace(arena: arena, points: points, degrees: turn, x: air + seen.maxX * points, y: cardHeight / 2 - seen.midY * points)
    }

    /// In a small card: how large the arena is, its turn, and the air on its right.
    private static let width = 104.0, height = 80.0, turn = ArenaFlat.row, air = 8.0
    /// A flat one is larger: many are nearly round, and the court must be seen.
    private static let flat = CGSize(width: 108, height: 88)
    /// What the words leave to it.
    static let wordsRight: CGFloat = air + width + 8

    /// What the eye sees of an arena turned like this, from the centre of its court, when `points` is 1. Stands that are open on
    /// one side are not in the middle.
    private static func seen(_ arena: Arena) -> CGRect {
        if let flat = arena.flat { return flat.seen }
        if let known = known[arena] { return known }
        let bowl = Bowl(pit: arena.pit, tiers: arena.tiers, scale: Arena.scale)
        let turned = CGAffineTransform(rotationAngle: turn * .pi / 180).scaledBy(x: bowl.scale, y: bowl.scale)
        let box = bowl.edge.reduce(CGRect.null) { $0.union(CGRect(origin: $1.applying(turned), size: .zero)) }
        known[arena] = box
        return box
    }
    private static var known: [Arena: CGRect] = [:]

    /// As wide as the card, whatever the tournament and the phone.
    static func live(_ tournament: Tournament) -> ArenaPlace {
        let wide = 0.93 * (UIScreen.main.bounds.width - 2 * Space.card)
        return middle(Arena(tournament), length: wide, photo: wide)
    }

    /// At the top of the page, in the units of a card: whole, under the status bar.
    static func page(_ tournament: Tournament) -> ArenaPlace {
        var place = middle(Arena(tournament), length: 216, photo: 256)
        place.y = 56 + place.reach.height
        return place
    }

    /// A photo is wider: seen from the side, its corners are empty.
    private static func middle(_ arena: Arena, length: Double, photo: Double) -> ArenaPlace {
        if arena.photo != nil { return ArenaPlace(arena: arena, points: photo, degrees: 0, x: 0, y: reach(arena, photo, 0).height - 34, fromMiddle: true) }
        // A flat one fits in the same box, 5 wide for 4 high.
        let points = arena.flat.map { min(photo / 2 / $0.half.width, photo * 0.4 / $0.half.height) } ?? length / 2 / arena.half.height
        return ArenaPlace(arena: arena, points: points, degrees: ArenaFlat.large, x: 0, y: reach(arena, points, ArenaFlat.large).height - 34, fromMiddle: true)
    }
}

// MARK: - The arena

/// An arena in its place, with its crowd: quiet, and bright when it is being played. Put it in a layer as wide as the card.
struct ArenaView: View {
    let place: ArenaPlace
    /// Moved to another place for now: the same picture, never drawn again.
    var from: ArenaPlace?
    /// It is being played: everyone is there, in the light, and now and then a wave goes round.
    var full = false
    @Environment(\.cardScheme) private var scheme
    @Environment(\.displayScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { card in
            let part = part, centre = centre(place, card.size.width), start = from.map { self.centre($0, card.size.width) } ?? centre
            let court = UnitPoint(x: -part.minX / part.width, y: -part.minY / part.height)
            ZStack {
                if place.arena.flat != nil, place.degrees == ArenaFlat.large {
                    StandingCrowd(picture: picture(.stadium, part))
                } else {
                    ArenaLayer(picture: picture(.stadium, part))
                }
                if let photo = place.arena.photo {
                    // The crowd is already in it.
                    if full, !reduceMotion {
                        let floor = UnitPoint(x: court.x + (photo.court.x - 0.5) * place.points / part.width, y: court.y + (photo.court.y - photo.height / 2) * place.points / part.height)
                        Wave(picture: picture(.standing, part), centre: floor)
                    }
                } else if place.arena.isDrawn {
                    Crowd(picture: { picture($0, part) }, full: full)
                }
            }
            .frame(width: part.width, height: part.height)
            .scaleEffect((from?.points ?? place.points) / place.points, anchor: court)
            .rotationEffect(.degrees((from?.degrees ?? place.degrees) - place.degrees), anchor: court)
            .position(x: whole(start.x + part.minX) + part.width / 2, y: whole(start.y + part.minY) + part.height / 2)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func centre(_ place: ArenaPlace, _ width: Double) -> CGPoint {
        CGPoint(x: place.fromMiddle ? width / 2 : width - place.x, y: place.y)
    }

    private func picture(_ layer: ArenaPicture.Layer, _ part: CGRect) -> ArenaPicture {
        ArenaPicture(arena: place.arena, night: scheme == .dark && place.arena.isDrawn, layer: layer, points: place.points, degrees: place.degrees, part: part, scale: scale)
    }

    /// Pictures start on a whole pixel and are never resized, to stay sharp.
    private func whole(_ length: Double) -> Double { (length * scale).rounded() / scale }

    /// What there is to draw.
    private var part: CGRect {
        if let flat = ArenaPicture(flat: place, scale: scale) { return flat.part }
        var reach = place.reach, edge = 10 + 0.05 * place.points
        if place.arena.isDrawn {
            let half = (place.arena.half.width + place.arena.half.height) * place.points
            reach = CGSize(width: min(half, reach.width * 1.12), height: min(half, reach.height * 1.12))
            edge = 10 + 24 * place.points
        }
        let size = CGSize(width: whole(reach.width + edge), height: whole(reach.height + edge))
        return CGRect(x: -size.width, y: -size.height, width: 2 * size.width, height: 2 * size.height)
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
                // A flat one comes at once: its card is fading over it.
                withAnimation(picture.arena.flat == nil ? .arrive : nil) { drawn = image }
            }
    }
}

/// A large flat stadium, where one person in five stands up for two seconds, each at their own time (Crowd.metal). Out of sight, or with
/// Reduce Motion, they all sit and nothing is kept for them.
private struct StandingCrowd: View {
    let picture: ArenaPicture
    @State private var crowd: (image: Image, since: Date)?
    @State private var onScreen = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let screen = UIScreen.main.bounds, runs = onScreen && scenePhase == .active && !reduceMotion
        TimelineView(.animation(minimumInterval: 1 / 30, paused: crowd == nil)) { now in
            ArenaLayer(picture: picture)
                .colorEffect(
                    ShaderLibrary.standing(
                        .image(crowd?.image ?? Image(uiImage: UIImage())), .float2(picture.part.size), .float(crowd.map { now.date.timeIntervalSince($0.since) } ?? 0)
                    ),
                    isEnabled: crowd != nil
                )
        }
        .onGeometryChange(for: Bool.self) { $0.frame(in: .global).intersects(screen) } action: { onScreen = $0 }
        .task(id: runs ? picture : nil) {
            crowd = nil
            guard runs, let image = await ArenaPictures.crowd(picture), !Task.isCancelled else { return }
            crowd = (Image(uiImage: image), .now)
        }
        .onDisappear { crowd = nil }
    }
}

/// The people of a live tournament, over the quiet ones of the picture: they light up all around the bowl when it goes live.
private struct Crowd: View {
    let picture: (ArenaPicture.Layer) -> ArenaPicture
    let full: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if full {
                // One after the other; with Reduce Motion, all at once and without a wave.
                ArenaLayer(picture: picture(.crowd)).transition(reduceMotion ? .opacity : AnyTransition(ComingIn()))
                if !reduceMotion { Wave(picture: picture(.standing)) }
            }
        }
    }
}

/// Now and then, a wave goes round the bowl. Out of sight, nobody stands up.
private struct Wave: View {
    let picture: ArenaPicture
    /// The court, which it goes around.
    var centre = UnitPoint.center
    /// How far it is; nil between two.
    @State private var turn: Double?
    @State private var onScreen = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        let screen = UIScreen.main.bounds
        ZStack {
            if let turn { ArenaLayer(picture: picture).mask { Crest(centre: centre).rotationEffect(.degrees(360 * turn), anchor: centre) } }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onGeometryChange(for: Bool.self) { $0.frame(in: .global).intersects(screen) } action: { onScreen = $0 }
        .task(id: onScreen && scenePhase == .active) {
            turn = nil
            guard onScreen, scenePhase == .active else { return }
            try? await Task.sleep(for: .seconds(2.5))
            while !Task.isCancelled {
                _ = await ArenaPictures.image(picture)
                turn = 0
                withAnimation(.linear(duration: 4)) { turn = 1 }
                try? await Task.sleep(for: .seconds(4))
                turn = nil
                try? await Task.sleep(for: .seconds(.random(in: 7...12)))
            }
        }
    }
}

/// The part of the bowl on its feet: a soft slice of the circle, starting out of sight of its own end.
private struct Crest: View {
    let centre: UnitPoint

    var body: some View {
        GeometryReader { box in
            let side = 2 * hypot(box.size.width, box.size.height)
            AngularGradient(stops: [
                .init(color: .clear, location: 0), .init(color: .white, location: 0.05), .init(color: .white, location: 0.09), .init(color: .clear, location: 0.15), .init(color: .clear, location: 1),
            ], center: .center)
            .frame(width: side, height: side)
            .position(x: box.size.width * centre.x, y: box.size.height * centre.y)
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

/// The arena as the small picture of a row.
struct ArenaEmblem: View {
    let tournament: Tournament
    var dark = false

    var body: some View {
        let arena = Arena(tournament), photo = arena.photo != nil
        let points = arena.flat.map { 62 / $0.seen.width } ?? (photo ? 66 : 0.098), degrees = arena.flat != nil ? ArenaFlat.row : photo ? 0 : 72
        let reach = ArenaPlace.reach(arena, points, degrees)
        ArenaView(place: ArenaPlace(arena: arena, points: points, degrees: degrees, x: 0, y: reach.height, fromMiddle: true))
            .colorMultiply(arena.light(dark: dark, drawn: 0.62))
            .frame(width: 62, height: 2 * reach.height)
    }
}

import SwiftUI

// MARK: - Its place

/// Where the arena is in its card, for the card and for the top of the page it opens.
struct ArenaPlace: Equatable {
    let arena: Arena
    let points, degrees: Double
    /// The centre of the stadium: from the right edge of the card (or from its middle), and from its top.
    let x: Double
    var y: Double
    var fromMiddle = false

    /// What the arena takes, on each side of its centre.
    var reach: CGSize { Self.reach(arena, points) }

    /// The same on a larger card.
    func grown(_ by: Double) -> ArenaPlace {
        ArenaPlace(arena: arena, points: points * by, degrees: degrees, x: x * by, y: y * by, fromMiddle: fromMiddle)
    }

    static func reach(_ arena: Arena, _ points: Double) -> CGSize {
        let half = arena.flat?.half ?? CGSize(width: 0.5, height: (arena.photo?.height ?? 0) / 2)
        return CGSize(width: half.width * points, height: half.height * points)
    }
}

extension ArenaPicture {
    /// The whole picture of the stadium, as large as in its place, in whole pixels.
    init(_ place: ArenaPlace, night: Bool, scale: Double) {
        let box = place.arena.box(place.degrees)
        func whole(_ length: Double) -> Double { (length * place.points * scale).rounded() / scale }
        let part = CGRect(x: box.minX * place.points, y: box.minY * place.points, width: whole(box.width), height: whole(box.height))
        self.init(arena: place.arena, night: night && place.arena.photo != nil, points: place.points, degrees: place.degrees, part: part, scale: scale)
    }
}

/// The place of each tournament's arena, on each kind of card and at the top of its page.
extension ArenaPlace {
    enum Size {
        /// In the list.
        case regular
        /// The next pick, with its countdown, in the Live tab.
        case hero
        /// The same in the Tournaments tab, where more comes under it: the arena is beside the countdown.
        case first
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
        // Very large words leave no room beside them.
        if size == .first, !UIApplication.shared.preferredContentSizeCategory.isAccessibilityCategory { return beside(Arena(tournament)) }
        let slam = tournament.category == .grandSlam
        // Over the words, in the middle: a Grand Slam, and the next pick.
        if slam || size != .regular { return middle(Arena(tournament), slam ? 276 : 262) }
        // Beside them, halfway up the card, and as large on every card. They all lie the same way, as seen from the same plane.
        let arena = Arena(tournament)
        if let seen = arena.flat?.seen {
            // Larger than a photo: many are nearly round, and the court must be seen.
            let points = min(108 / seen.width, 88 / seen.height)
            return ArenaPlace(arena: arena, points: points, degrees: ArenaFlat.row, x: air + seen.maxX * points, y: cardHeight / 2 - seen.midY * points)
        }
        let photo = arena.photo!, points = min(width, 80 / photo.height)
        return ArenaPlace(arena: arena, points: points, degrees: 0, x: air + width / 2, y: cardHeight / 2 + (photo.height / 2 - photo.middle) * points)
    }

    /// In a small card: how wide the arena is, and the air on its right.
    private static let width = 104.0, air = 8.0
    /// What the words leave to it.
    static let wordsRight: CGFloat = air + width + 8

    /// Beside the countdown: how high the two are, and what the words leave to the arena; over them, how high the name and its line are.
    static let besideHeight = 126.0, besideRight = air + 160 + 8
    static var besideTop: CGFloat { UIFontMetrics(forTextStyle: .title1).scaledValue(for: 72) }

    private static func beside(_ arena: Arena) -> ArenaPlace {
        let place = middle(arena, 160), points = min(place.points, arena.photo.map { besideHeight / $0.height } ?? .infinity)
        let low = arena.photo.map { ($0.height / 2 - $0.middle) * points } ?? 0
        return ArenaPlace(arena: arena, points: points, degrees: place.degrees, x: air + 80, y: Space.card + besideTop + besideHeight / 2 + low)
    }

    /// As wide as the card, whatever the tournament and the phone.
    static func live(_ tournament: Tournament) -> ArenaPlace {
        middle(Arena(tournament), 0.93 * (UIScreen.main.bounds.width - 2 * Space.card))
    }

    /// At the top of the page, in the units of a card: whole, under the status bar.
    static func page(_ tournament: Tournament) -> ArenaPlace {
        var place = middle(Arena(tournament), 256)
        place.y = 56 + place.reach.height
        return place
    }

    /// As wide as asked; a flat one fits in a box 5 wide for 4 high.
    private static func middle(_ arena: Arena, _ width: Double) -> ArenaPlace {
        let points = arena.flat.map { min(width / 2 / $0.half.width, width * 0.4 / $0.half.height) } ?? width
        return ArenaPlace(arena: arena, points: points, degrees: arena.flat == nil ? 0 : ArenaFlat.large, x: 0, y: reach(arena, points).height - 34, fromMiddle: true)
    }
}

// MARK: - The arena

/// An arena in its place, with its crowd. Put it in a layer as wide as the card.
struct ArenaView: View {
    let place: ArenaPlace
    /// Moved to another place for now: the same picture, never made again.
    var from: ArenaPlace?
    let mood: ArenaMood
    @Environment(\.displayScale) private var scale

    var body: some View {
        GeometryReader { card in
            let picture = ArenaPicture(place, night: mood.night, scale: scale), part = picture.part
            let centre = centre(place, card.size.width), start = from.map { self.centre($0, card.size.width) } ?? centre
            let middle = UnitPoint(x: -part.minX / part.width, y: -part.minY / part.height)
            // In a small card, its crowd stays still.
            ZStack { if place.reach.width > 60 { StandingCrowd(picture: picture) } else { ArenaLayer(picture: picture) } }
                .frame(width: part.width, height: part.height)
                .scaleEffect((from?.points ?? place.points) / place.points, anchor: middle)
                .rotationEffect(.degrees((from?.degrees ?? place.degrees) - place.degrees), anchor: middle)
                .position(x: whole(start.x + part.minX) + part.width / 2, y: whole(start.y + part.minY) + part.height / 2)
        }
        .colorMultiply(place.arena.light(mood))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func centre(_ place: ArenaPlace, _ width: Double) -> CGPoint {
        CGPoint(x: place.fromMiddle ? width / 2 : width - place.x, y: place.y)
    }

    /// Pictures start on a whole pixel and are never resized, to stay sharp.
    private func whole(_ length: Double) -> Double { (length * scale).rounded() / scale }
}

/// A picture, or nothing for the moment it takes to make it. When night falls or day comes, one fades into the other.
private struct ArenaLayer: View {
    let picture: ArenaPicture
    @State private var drawn: UIImage?

    var body: some View {
        let image = ArenaPictures.ready(picture) ?? drawn
        ZStack { if let image { Image(uiImage: image).resizable().id(ObjectIdentifier(image)).transition(.opacity) } }
            .task(id: picture) {
                let image = await ArenaPictures.image(picture)
                // The first one comes at once: its card is fading over it.
                withAnimation(drawn == nil ? nil : .arrive) { drawn = image }
            }
    }
}

/// A large stadium, where one person in five stands up for two seconds, each at their own time (Crowd.metal). Out of sight, or with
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
                .colorEffect(shader(crowd?.image, at: crowd.map { now.date.timeIntervalSince($0.since) } ?? 0), isEnabled: crowd != nil)
        }
        .onGeometryChange(for: Bool.self) { $0.frame(in: .global).intersects(screen) } action: { onScreen = $0 }
        .task(id: runs ? picture : nil) {
            crowd = nil
            guard runs, let image = await ArenaPictures.crowd(picture), !Task.isCancelled else { return }
            // Ready before its first frame, which would wait for it.
            try? await shader(Image(uiImage: image), at: 0).compile(as: .colorEffect)
            guard !Task.isCancelled else { return }
            crowd = (Image(uiImage: image), .now)
        }
        .onDisappear { crowd = nil }
    }

    private func shader(_ crowd: Image?, at time: Double) -> Shader {
        ShaderLibrary.standing(.image(crowd ?? Image(uiImage: UIImage())), .float2(picture.part.size), .float(time))
    }
}

/// The stadium of a tournament, still, as large as it fits in a box: in a row, on the globe, in the profile. Under its lights while
/// the tournament is being played.
struct StadiumPicture: View {
    let tournament: Tournament
    let size: CGSize

    var body: some View {
        let arena = Arena(tournament), height = arena.photo?.height ?? 1
        // A photo, or the picture of the rows: the box of what the eye sees, in the units of the arena.
        let seen = arena.flat?.seen ?? CGRect(x: -0.5, y: -height / 2, width: 1, height: height)
        let points = min(size.width / seen.width, size.height / seen.height)
        let place = ArenaPlace(
            arena: arena, points: points, degrees: arena.flat == nil ? 0 : ArenaFlat.row,
            x: size.width / 2 + seen.midX * points, y: size.height / 2 - seen.midY * points
        )
        ArenaView(place: place, mood: ArenaMood(night: tournament.status == .live, dark: false)).frame(width: size.width, height: size.height)
    }
}

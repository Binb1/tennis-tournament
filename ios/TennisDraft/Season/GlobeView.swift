import MapKit
import SwiftUI

/// The tour on a globe, with my route (src/components/season/globe/Globe.tsx): Apple's satellite map, cut to the ball. All that it
/// says is also in the lists of its page: VoiceOver skips it.
struct GlobeView: View {
    let pins: [GlobePin]
    /// The stops of my season, in order.
    var route: [UUID] = []
    /// How many of them are over: the route is a line up to the stop after them, then dots up to the next one.
    var done = 0
    let chosen: UUID?
    /// How near the camera is to the chosen stop; nil for the whole globe.
    var close: Closeness?
    /// The last leg is drawn as the camera goes to its end.
    var draws = false
    /// Turned by hand since it last went to a stop: back to false, it goes to the chosen one again. nil: it is only to look at.
    var turned: Binding<Bool>?
    /// A tap on a stop.
    var choose: (UUID) -> Void = { _ in }

    enum Closeness: Double { case near = 9.8, nearer = 10.3, nearest = 10.8 }

    /// From one stop to another, or where the finger threw it.
    @State private var motion: Motion?
    @State private var moving = false
    /// Under the fingers.
    @State private var held: Eye?
    @State private var grip: Grip?
    @State private var trail = Trail()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { box in
            TimelineView(.animation(paused: !moving && grip == nil)) { now in
                let eye = held ?? (moving ? motion?.eye(at: now.date) : motion?.end) ?? goal(box.size)
                let lens = Lens(eye: eye, size: box.size)
                GlobeScene(
                    pins: pins, route: route, done: done, chosen: chosen, tip: draws && moving ? motion?.progress(at: now.date) ?? 1 : 1, lens: lens, drawn: moving || grip != nil ? trail.before(lens, at: now.date) : lens,
                    touched: turned == nil ? nil : { touch($0, box.size) }
                )
            }
            .onAppear {
                guard motion == nil else { return }
                let end = goal(box.size)
                fly(from: Eye(latitude: end.latitude, longitude: end.longitude - 50, zoom: end.zoom - 0.2), to: end, 2.2)
            }
            .onChange(of: [chosen.map(AnyHashable.init), close.map(AnyHashable.init)]) { fly(from: eye(box.size), to: goal(box.size), 1.5) }
            .onChange(of: turned?.wrappedValue) { if turned?.wrappedValue == false { fly(from: eye(box.size), to: goal(box.size), 1.2) } }
            .onChange(of: box.size) { old, new in
                if turned?.wrappedValue == true {
                    held = eye(old)
                    held?.zoom += Lens.whole(new) - Lens.whole(old)
                } else {
                    fly(from: goal(new), to: goal(new), 0)
                }
            }
        }
        .task(id: motion?.start) {
            guard let motion, motion.seconds > 0 else { moving = false; return }
            moving = true
            try? await Task.sleep(for: .seconds(motion.seconds + 0.05))
            if !Task.isCancelled { moving = false }
        }
        .accessibilityHidden(true)
    }

    // MARK: The camera

    /// The whole globe is seen a little from above the middle latitudes: it does not show a pole. (A small one goes further, as the name
    /// over the stop would leave it.) With no stop, Europe.
    private func goal(_ size: CGSize) -> Eye {
        let point = pins.first { $0.id == chosen }?.point
        let whole = Lens.whole(size)
        guard let point else { return Eye(latitude: 36, longitude: 8, zoom: whole) }
        return Eye(latitude: close == nil ? max(-14, min(size.height < 260 ? 46 : 36, point.latitude)) : point.latitude, longitude: point.longitude, zoom: close?.rawValue ?? whole)
    }

    private func eye(_ size: CGSize) -> Eye { held ?? motion?.eye(at: .now) ?? goal(size) }

    private func fly(from: Eye, to: Eye, _ seconds: Double) {
        (held, grip) = (nil, nil)
        motion = .flight(from: from, to: to, seconds: reduceMotion ? 0 : seconds)
        turned?.wrappedValue = false
    }

    // MARK: The fingers

    private func touch(_ touch: Touch, _ size: CGSize) {
        let eye = eye(size)
        switch touch {
        case .down:
            held = eye // caught as it runs
            if moving { turned?.wrappedValue = true }
        case .hold(let at, let scale, let fingers):
            // The point of the ground under the fingers stays there; another finger takes another point.
            if grip?.fingers != fingers { grip = Grip(eye: eye, at: at, scale: scale, fingers: fingers, size: size) }
            held = grip?.eye(at: at, scale: scale, size: size)
            turned?.wrappedValue = true
        case .up(let speed):
            guard grip != nil, let held, !reduceMotion else { grip = nil; return }
            (motion, self.held, grip) = (.run(from: held, speed: speed, size: size), nil, nil)
        case .tap(let at):
            tap(at, size)
        case .twoTaps(let at):
            held = nil
            motion = .flight(from: eye, to: Grip(eye: eye, at: at, scale: 1, fingers: 1, size: size).eye(at: at, scale: 2.5, size: size), seconds: reduceMotion ? 0 : 0.4)
            turned?.wrappedValue = true
        }
    }

    /// The nearest stop to the finger.
    private func tap(_ at: CGPoint, _ size: CGSize) {
        let lens = Lens(eye: eye(size), size: size)
        let near = pins.compactMap { pin in
            lens.point(pin.point).map { (pin.id, hypot($0.x - at.x, $0.y - (pin.id == chosen ? 20 : 0) - at.y)) }
        }.min { $0.1 < $1.1 }
        if let near, near.1 < 32 { choose(near.0) }
    }
}

/// A stop of the globe.
struct GlobePin: Identifiable {
    enum Kind: Int { case now, won, done, mine, other }

    let id: UUID
    let point: Place
    let name: String
    let tournament: Tournament
    /// `now`: what there is to do or what is on. `done`, `won`: played. `mine`: I play it later. `other`: not mine.
    let kind: Kind

    var color: Color { tournament.court.id.surface.color }
}

extension Theme.ID.Surface {
    /// In the colours of our courts: Roland-Garros, Wimbledon and, for every hard court, the US Open.
    var color: Color {
        switch self {
        case .clay: Theme[.clay].court(.light)
        case .grass: Theme[.wimbledon].court(.light)
        case .hard: Theme[.usopen].court(.light)
        }
    }

    var name: LocalizedStringResource {
        switch self { case .clay: .tourClay; case .grass: .tourGrass; case .hard: .tourHard }
    }
}

// MARK: - The camera

/// Over which point the camera is, and how near: a radian of ground is 2^zoom points on the screen.
private struct Eye: Equatable {
    var latitude, longitude, zoom: Double
}

/// A movement of the camera by itself.
private struct Motion {
    let start = Date.now
    let seconds: Double
    /// Where it is after some seconds.
    private let path: (Double) -> Eye

    /// From one point to another by the shortest way. A long one goes up, then down.
    static func flight(from: Eye, to: Eye, seconds: Double) -> Motion {
        let east = remainder(to.longitude - from.longitude, 360), north = to.latitude - from.latitude
        let up = min(1.6, hypot(east, north) / 35) * max(0, min(1, min(from.zoom, to.zoom) - 8.6))
        return Motion(seconds: seconds) { now in
            let t = Self.progress(now, of: seconds)
            return Eye(latitude: from.latitude + north * t, longitude: from.longitude + east * t, zoom: from.zoom + (to.zoom - from.zoom) * t - up * 4 * t * (1 - t))
        }
    }

    /// The ball runs on as fast as the finger let it go, in points a second, and slows down as everything that scrolls.
    static func run(from: Eye, speed: CGPoint, size: CGSize) -> Motion {
        let farthest = Lens.farthest(from.zoom, size)
        let degrees = 180 / .pi / exp2(from.zoom), slower = -1000 * log(UIScrollView.DecelerationRate.normal.rawValue)
        let fast = hypot(speed.x, speed.y) * degrees, tamed = min(1, min(220, 1500 * degrees) / max(1, fast)) // at most a third of a turn
        let east = -speed.x * degrees * tamed / max(0.4, cos(from.latitude * .pi / 180)), north = speed.y * degrees * tamed
        return Motion(seconds: max(0, log(max(1, fast * tamed / (40 * degrees))) / slower)) { now in
            let run = (1 - exp(-slower * now)) / slower
            return Eye(latitude: max(-farthest, min(farthest, from.latitude + north * run)), longitude: from.longitude + east * run, zoom: from.zoom)
        }
    }

    var end: Eye { path(seconds) }
    func eye(at now: Date) -> Eye { path(max(0, min(seconds, now.timeIntervalSince(start)))) }
    func progress(at now: Date) -> Double { Self.progress(now.timeIntervalSince(start), of: seconds) }
    private static func progress(_ now: Double, of seconds: Double) -> Double { seconds > 0 ? UnitCurve.easeInOut.value(at: max(0, min(1, now / seconds))) : 1 }

    private init(seconds: Double, path: @escaping (Double) -> Eye) { (self.seconds, self.path) = (seconds, path) }
}

/// The point of the ground that the fingers hold. The camera turns round the earth, north up, so that it stays under them.
private struct Grip {
    let fingers: Int
    private let scale, zoom: Double
    /// In radians.
    private let latitude, longitude: Double
    /// What the edge of the ball adds, where the ground cannot be held: the same all along.
    private var slip = (north: 0.0, east: 0.0)

    init(eye: Eye, at: CGPoint, scale: Double, fingers: Int, size: CGSize) {
        (self.fingers, self.scale, zoom) = (fingers, scale, eye.zoom)
        let ray = Lens(eye: eye, size: size).ray(at), tilt = eye.latitude * .pi / 180
        latitude = asin(max(-1, min(1, ray.y * cos(tilt) + ray.z * sin(tilt))))
        longitude = eye.longitude * .pi / 180 + atan2(ray.x, ray.z * cos(tilt) - ray.y * sin(tilt))
        let held = self.eye(at: at, scale: scale, size: size)
        slip = (eye.latitude - held.latitude, eye.longitude - held.longitude)
    }

    func eye(at: CGPoint, scale: Double, size: CGSize) -> Eye {
        let zoom = max(Lens.whole(size), min(13.5, zoom + log2(scale / self.scale)))
        let ray = Lens(eye: Eye(latitude: 0, longitude: 0, zoom: zoom), size: size).ray(at)
        // A point near a pole cannot go as far sideways as the finger: from there the ball only follows.
        let side = ray.x / max(0.05, cos(latitude)), reach = 0.9
        let turn = abs(side) < reach ? asin(side) : copysign(asin(reach) + (abs(side) - reach) * 2.3, side)
        let tilt = atan2(sin(latitude), cos(latitude) * max(cos(asin(reach)), cos(turn))) - atan2(ray.y, ray.z)
        let farthest = Lens.farthest(zoom, size)
        return Eye(latitude: max(-farthest, min(farthest, tilt * 180 / .pi + slip.north)), longitude: (longitude - turn) * 180 / .pi + slip.east, zoom: zoom)
    }
}

/// Where things are on the screen: the lens of Apple's map, which opens at 30 degrees. (Its own conversion of a point
/// answers for a flat map, and its pins stay on the edge of the ball when they are behind it.)
private struct Lens {
    let eye: Eye
    let size: CGSize
    /// From the camera to the ground, in radii of the earth.
    let altitude: Double
    private let focal: Double

    static func focal(_ size: CGSize) -> Double { size.height / 2 / tan(.pi / 12) }
    /// The zoom that shows the whole ball.
    static func whole(_ size: CGSize) -> Double { log2(focal(size) / (sqrt(1 + pow(focal(size) / radius(size), 2)) - 1)) }
    private static func radius(_ size: CGSize) -> Double { min(size.width * 0.44, size.height * 0.485) }

    init(eye: Eye, size: CGSize) {
        self.eye = eye
        self.size = size
        focal = Self.focal(size)
        altitude = focal / exp2(eye.zoom)
    }

    /// How far north or south the camera can be: further, Apple's map only comes nearer the ground.
    static func farthest(_ zoom: Double, _ size: CGSize) -> Double { min(80, acos(min(1, max(size.width, size.height * 0.95) / .pi / exp2(zoom))) * 180 / .pi - 0.5) }

    /// The ball on the screen.
    var radius: Double { focal / sqrt(pow(1 + altitude, 2) - 1) }
    var scale: Double { exp2(eye.zoom) }
    var centre: CGPoint { CGPoint(x: size.width / 2, y: size.height / 2) }

    var camera: MKMapCamera {
        MKMapCamera(
            lookingAtCenter: CLLocationCoordinate2D(latitude: eye.latitude, longitude: remainder(eye.longitude, 360)),
            fromDistance: altitude * 6_371_000, pitch: 0, heading: 0
        )
    }

    /// The ground under a point of the screen, seen from the centre of the ball: to the right, up, and towards us. Near the edge, where
    /// the ground turns away, and beside the ball, it goes on at the same pace.
    func ray(_ at: CGPoint) -> (x: Double, y: Double, z: Double) {
        let (x, y) = (at.x - centre.x, centre.y - at.y), far = hypot(x, y)
        guard far > 0.01 else { return (0, 0, 1) }
        func angle(_ far: Double) -> Double { let seen = atan(far / focal); return asin(min(1, (1 + altitude) * sin(seen))) - seen }
        let sure = radius * 0.9, turn = far < sure ? angle(far) : min(1.5, angle(sure) * far / sure)
        return (sin(turn) * x / far, sin(turn) * y / far, cos(turn))
    }

    /// nil: behind the earth.
    func point(_ place: Place) -> CGPoint? { point(Ball(place)) }

    func point(_ at: Ball) -> CGPoint? {
        let (sinLat, cosLat) = (sin(eye.latitude * .pi / 180), cos(eye.latitude * .pi / 180))
        let (sinLon, cosLon) = (sin(eye.longitude * .pi / 180), cos(eye.longitude * .pi / 180))
        let ahead = at.x * cosLon + at.y * sinLon
        let depth = at.z * sinLat + ahead * cosLat
        guard depth * (1 + altitude) > 1.01 else { return nil }
        let size = focal / (1 + altitude - depth)
        return CGPoint(x: centre.x + size * (at.y * cosLon - at.x * sinLon), y: centre.y - size * (at.z * cosLat - ahead * sinLat))
    }
}

/// The camera of the frame before.
private final class Trail {
    private var date: Date?
    private var now, last: Lens?

    func before(_ lens: Lens, at date: Date) -> Lens {
        if date != self.date { (self.date, last) = (date, now) }
        now = lens
        return last ?? lens
    }
}

/// A point of the ball, whose radius is 1.
private struct Ball {
    var x, y, z: Double

    init(_ place: Place) {
        let (lat, lon) = (place.latitude * .pi / 180, place.longitude * .pi / 180)
        (x, y, z) = (cos(lat) * cos(lon), cos(lat) * sin(lon), sin(lat))
    }

    /// From one to the other along the ground, by the shortest way.
    static func way(_ a: Place, _ b: Place) -> [Ball] {
        let (p, q) = (Ball(a), Ball(b))
        let angle = acos(min(1, p.x * q.x + p.y * q.y + p.z * q.z))
        guard angle > 1e-6 else { return [] }
        let steps = max(4, Int(angle * 40))
        return (0...steps).map { step in
            let t = Double(step) / Double(steps), from = sin((1 - t) * angle) / sin(angle), to = sin(t * angle) / sin(angle)
            var point = p
            (point.x, point.y, point.z) = (from * p.x + to * q.x, from * p.y + to * q.y, from * p.z + to * q.z)
            return point
        }
    }
}

// MARK: - What it shows

private struct GlobeScene: View {
    let pins: [GlobePin]
    let route: [UUID]
    let done: Int
    let chosen: UUID?
    /// How much of the last leg there is, from 0 to 1.
    let tip: Double
    let lens: Lens
    /// What Apple's map shows now: it draws one frame late, and the stops and the route wait for it.
    let drawn: Lens
    var touched: ((Touch) -> Void)?
    @State private var loaded = false

    var body: some View {
        let cut = lens.radius - 1 // none of the black sky
        let ball = Circle().size(width: 2 * cut, height: 2 * cut).offset(x: lens.centre.x - cut, y: lens.centre.y - cut)
        // Close, the ball is larger than its box: the map ends as a card does.
        let whole = max(0, min(1, 1 - (lens.radius / lens.size.width - 0.46) * 4))
        ZStack {
            light.opacity(whole)
            ZStack {
                Color(hex: 0x1b4f8f) // the sea, until the map is there or without a network
                SatelliteMap(lens: lens, touched: touched, loaded: $loaded)
                    .saturation(1.25)
                    .overlay { Color(hex: 0x1d4f9a).opacity(0.3 * whole).blendMode(.plusLighter).allowsHitTesting(false) } // our blue, by night too
                    .opacity(loaded ? 1 : 0).animation(.smooth(duration: 0.6), value: loaded)
                edge.opacity(whole)
                Route(legs: legs, tip: tip, lens: drawn)
            }
            .clipShape(ball)
            standing
        }
        // Halfway, the box goes from nothing to a card.
        .clipShape(.rect(cornerRadius: (Space.corner + Space.card) * (1 - whole), style: .continuous).inset(by: Space.card - (Space.card + 50) * whole))
    }

    /// The light round the ball.
    private var light: some View {
        let side = 2 * lens.radius
        return ZStack {
            Circle().fill(Color(hex: 0x6e91ff).opacity(0.45)).frame(width: side * 1.04, height: side * 1.04).blur(radius: lens.radius * 0.11)
            Circle().fill(Color(hex: 0xafc3ff).opacity(0.6)).frame(width: side * 1.01, height: side * 1.01).blur(radius: lens.radius * 0.025)
        }
        .position(lens.centre)
    }

    /// The same light on the edge of the ball.
    private var edge: some View {
        RadialGradient(stops: [
            .init(color: Color(hex: 0x96afff).opacity(0), location: 0.72), .init(color: Color(hex: 0xb4c8ff).opacity(0.12), location: 0.9), .init(color: Color(hex: 0xd7e1ff).opacity(0.3), location: 1),
        ], center: .center, startRadius: 0, endRadius: lens.radius)
        .allowsHitTesting(false)
    }

    private var legs: [Route.Leg] {
        let byID = Dictionary(pins.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let stops = route.compactMap { byID[$0] }
        return zip(stops, stops.dropFirst()).enumerated().compactMap { place, leg in
            let age = done - place - 1
            return age < -1 ? nil : Route.Leg(from: leg.0.point, to: leg.1.point, color: leg.1.color, age: age)
        }
    }

    // MARK: The stops

    private var standing: some View {
        let shown = pins.filter { $0.kind != .other || $0.id == chosen || lens.scale > 600 }
        let stadiums = withStadium(shown)
        return ZStack {
            ForEach(shown) { pin in
                let at = drawn.point(pin.point)
                Spot(pin: pin, chosen: pin.id == chosen, stadium: stadiums.contains(pin.id))
                    .opacity(at == nil ? 0 : 1)
                    .animation(.arrive, value: at == nil)
                    .position(at ?? lens.centre)
                    .zIndex(pin.id == chosen ? 3 : Double(2) - Double(pin.kind.rawValue) / 10)
            }
        }
        .allowsHitTesting(false)
    }

    /// The stops with room for their stadium: the chosen one first, then what is on. The others stay dots until the camera is
    /// closer: from far, a stadium is as large as a country.
    private func withStadium(_ pins: [GlobePin]) -> Set<UUID> {
        guard lens.scale > 700 else { return chosen.map { [$0] } ?? [] }
        var list: [CGPoint] = [], ids: Set<UUID> = []
        for pin in pins.filter({ $0.kind != .other || $0.id == chosen }).sorted(by: { ($0.id == chosen ? -1 : $0.kind.rawValue) < ($1.id == chosen ? -1 : $1.kind.rawValue) }) {
            guard let at = drawn.point(pin.point), !list.contains(where: { abs($0.x - at.x) < 50 && abs($0.y - at.y) < 42 }) else { continue }
            list.append(at)
            ids.insert(pin.id)
        }
        return ids
    }
}

/// A stop: a dot in the colour of its surface. Full: played. White inside: to come. Yellow round it: on now, or to do. Its stadium
/// stands on it when there is room.
private struct Spot: View {
    let pin: GlobePin
    let chosen, stadium: Bool

    var body: some View {
        let side: CGFloat = chosen ? 18 : pin.kind == .other ? 9 : 14
        Circle().fill(pin.kind == .mine ? .white : pin.color)
            .stroke(pin.kind == .now ? .ball : pin.kind == .mine ? pin.color : .white, lineWidth: chosen ? 3 : pin.kind == .other ? 1.25 : 2)
            .frame(width: side, height: side)
            .background { if chosen && pin.kind == .now { Circle().fill(Color.ball.opacity(0.45)).frame(width: 36, height: 36).breathing() } }
            .overlay(alignment: .bottom) {
                if stadium {
                    VStack(spacing: 2) {
                        if chosen {
                            Text(pin.name).font(.display(17, relativeTo: .subheadline)).textCase(.uppercase).lineLimit(1).fixedSize()
                                .foregroundStyle(StadiumLook.ink)
                                .padding(.horizontal, 9).padding(.vertical, 3)
                                .background(.white, in: .rect(cornerRadius: 9, style: .continuous))
                        }
                        StadiumPicture(tournament: pin.tournament, size: CGSize(width: 64, height: 54))
                    }
                    .scaleEffect(chosen ? 1 : 0.76, anchor: .bottom)
                    .fixedSize()
                    .offset(y: -side / 2)
                    .transition(.opacity)
                }
            }
            .animation(.arrive, value: stadium)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

/// My route: the last legs in the colour of their court between two white lines, the older ones thin, the next one in dots.
private struct Route: View {
    struct Leg {
        let from, to: Place
        let color: Color
        /// 0: the last one played. -1: the next one.
        let age: Int
    }

    let legs: [Leg]
    let tip: Double
    let lens: Lens

    var body: some View {
        Canvas { canvas, _ in
            for leg in legs {
                let path = path(leg)
                switch leg.age {
                case ..<0: canvas.stroke(path, with: .color(.white.opacity(0.85)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [0.1, 6.5]))
                case 5...: canvas.stroke(path, with: .color(.white.opacity(0.4)), style: StrokeStyle(lineWidth: 1, lineCap: .round))
                default:
                    canvas.stroke(path, with: .color(.white), style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                    canvas.stroke(path, with: .color(leg.color), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                }
            }
        }
        .allowsHitTesting(false)
    }

    private func path(_ leg: Leg) -> Path {
        var path = Path(), on = false
        let way = Ball.way(leg.from, leg.to)
        for ball in leg.age == 0 ? way.prefix(Int((Double(way.count) * tip).rounded(.up))) : way[...] {
            guard let at = lens.point(ball) else { on = false; continue }
            if on { path.addLine(to: at) } else { path.move(to: at) }
            on = true
        }
        return path
    }
}

// MARK: - Apple's map

/// What the fingers do.
private enum Touch {
    case down
    /// Where they are, the middle of two, and how far apart they went.
    case hold(CGPoint, scale: Double, fingers: Int)
    case up(speed: CGPoint)
    case tap(CGPoint), twoTaps(CGPoint)
}

/// The earth as Apple shows it, by day and by night, with its names in the language of the phone. The camera is ours: Apple's own
/// fingers come nearer the ground as they go north, and show a flat map.
private struct SatelliteMap: UIViewRepresentable {
    let lens: Lens
    /// nil: it is only to look at.
    let touched: ((Touch) -> Void)?
    @Binding var loaded: Bool

    func makeUIView(context: Context) -> Globe {
        let map = Globe()
        let look = MKHybridMapConfiguration(elevationStyle: .realistic)
        look.pointOfInterestFilter = .excludingAll
        map.preferredConfiguration = look
        (map.isScrollEnabled, map.isZoomEnabled, map.isRotateEnabled, map.isPitchEnabled, map.showsCompass) = (false, false, false, false, false)
        map.insetsLayoutMarginsFromSafeArea = false
        map.delegate = context.coordinator
        if touched != nil { context.coordinator.watch(map) }
        return map
    }

    func updateUIView(_ map: Globe, context: Context) {
        context.coordinator.view = self
        // Apple's name and its legal link, where the ball is wide enough for them in every language. The same margins on both sides: they
        // move the centre too.
        let side = lens.size.width / 2 - 92, end = max(8, lens.centre.y - sqrt(max(0, pow(lens.radius, 2) - 84 * 84)) + 6)
        map.layoutMargins = UIEdgeInsets(top: end, left: side, bottom: end, right: side)
        map.camera = lens.camera
    }

    func makeCoordinator() -> Watcher { Watcher(self) }

    /// The left edge of the screen stays to the system.
    final class Globe: MKMapView {
        override func point(inside point: CGPoint, with event: UIEvent?) -> Bool { super.point(inside: point, with: event) && convert(point, to: nil).x > 20 }
    }

    final class Watcher: NSObject, MKMapViewDelegate, UIGestureRecognizerDelegate {
        var view: SatelliteMap
        private let down = UILongPressGestureRecognizer(), pan = UIPanGestureRecognizer(), pinch = UIPinchGestureRecognizer(), tap = UITapGestureRecognizer(), twoTaps = UITapGestureRecognizer()

        init(_ view: SatelliteMap) { self.view = view }

        func mapViewDidFinishLoadingMap(_ map: MKMapView) { view.loaded = true }
        func mapViewDidFinishRenderingMap(_ map: MKMapView, fullyRendered: Bool) { if fullyRendered { view.loaded = true } }

        func watch(_ map: MKMapView) {
            down.minimumPressDuration = 0
            pan.maximumNumberOfTouches = 2
            twoTaps.numberOfTapsRequired = 2
            tap.require(toFail: twoTaps)
            for recognizer in [down, pan, pinch, tap, twoTaps] {
                recognizer.addTarget(self, action: #selector(act))
                recognizer.delegate = self
                recognizer.cancelsTouchesInView = recognizer == pan || recognizer == pinch // the legal link still opens
                map.addGestureRecognizer(recognizer)
            }
        }

        @objc private func act(_ recognizer: UIGestureRecognizer) {
            let at = recognizer.location(in: recognizer.view)
            switch recognizer {
            case down: if down.state == .began { view.touched?(.down) }
            case tap: view.touched?(.tap(at))
            case twoTaps: view.touched?(.twoTaps(at))
            default:
                let on = [pan, pinch].filter { $0.state == .began || $0.state == .changed }
                if let last = on.last {
                    let two = last == pinch && pinch.numberOfTouches > 1
                    view.touched?(.hold((two ? pinch : on[0]).location(in: recognizer.view), scale: two ? pinch.scale : 1, fingers: two ? 2 : on[0].numberOfTouches == 2 ? 3 : 1))
                } else if recognizer.state != .began {
                    view.touched?(.up(speed: pan.state == .ended ? pan.velocity(in: pan.view) : .zero))
                }
            }
        }

        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { other.view == recognizer.view }
        /// The page waits: it does not scroll under a finger that turns the globe.
        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool { (recognizer == pan || recognizer == pinch) && other.view is UIScrollView }
    }
}

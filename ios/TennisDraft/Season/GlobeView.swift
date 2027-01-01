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
    /// A tap on a stop, unless it is only to look at.
    var choose: ((UUID) -> Void)?

    enum Closeness: Double { case near = 9.8, nearer = 10.3, nearest = 10.8 }

    @State private var flight: Flight?
    @State private var flying = false
    @State private var held: Eye?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { box in
            TimelineView(.animation(paused: !flying)) { now in
                let eye = (flying ? flight?.eye(at: now.date) : flight?.to) ?? goal(box.size)
                GlobeScene(pins: pins, route: route, done: done, chosen: chosen, tip: draws && flying ? flight?.progress(at: now.date) ?? 1 : 1, lens: Lens(eye: eye, size: box.size))
            }
            .contentShape(.rect)
            .gesture(Turn(enabled: choose != nil) { turn($0, box.size) })
            .simultaneousGesture(pinch(box.size), isEnabled: choose != nil)
            .simultaneousGesture(SpatialTapGesture().onEnded { tap($0.location, box.size) }, isEnabled: choose != nil)
            .onAppear {
                guard flight == nil else { return }
                let end = goal(box.size)
                fly(from: Eye(latitude: end.latitude, longitude: end.longitude - 50, zoom: end.zoom - 0.2), to: end, 2.2)
            }
            .onChange(of: [chosen.map(AnyHashable.init), close.map(AnyHashable.init)]) { fly(from: eye(box.size), to: goal(box.size), 1.5) }
            .onChange(of: box.size) { fly(from: goal(box.size), to: goal(box.size), 0) }
        }
        .task(id: flight?.start) {
            guard let flight, flight.seconds > 0 else { flying = false; return }
            flying = true
            try? await Task.sleep(for: .seconds(flight.seconds + 0.05))
            if !Task.isCancelled { flying = false }
        }
        .accessibilityHidden(true)
    }

    // MARK: The camera

    /// The whole globe is seen a little from above the middle latitudes: it does not show a pole. With no stop, Europe.
    private func goal(_ size: CGSize) -> Eye {
        let point = pins.first { $0.id == chosen }?.point
        let whole = Lens.whole(size)
        guard let point else { return Eye(latitude: 36, longitude: 8, zoom: whole) }
        return Eye(latitude: close == nil ? max(-14, min(36, point.latitude)) : point.latitude, longitude: point.longitude, zoom: close?.rawValue ?? whole)
    }

    private func eye(_ size: CGSize) -> Eye { flight?.eye(at: .now) ?? goal(size) }

    private func fly(from: Eye, to: Eye, _ seconds: Double, _ curve: UnitCurve = .easeInOut) {
        flight = Flight(from: from, to: to, start: .now, seconds: reduceMotion ? 0 : seconds, curve: curve)
    }

    // MARK: The fingers

    /// The ground stays under the finger, then goes on a little.
    private func turn(_ pan: Turn.Pan, _ size: CGSize) {
        let start = held ?? eye(size)
        func moved(_ by: CGSize) -> Eye { start.moved(by: by, whole: goal(size).zoom) }
        switch pan {
        case .began: held = eye(size)
        case .moved(let by): fly(from: moved(by), to: moved(by), 0)
        case .ended(let by, let speed):
            let end = CGSize(width: by.width + 0.25 * speed.width, height: by.height + 0.25 * speed.height)
            fly(from: moved(by), to: moved(end), 0.7, .easeOut)
            held = nil
        }
    }

    private func pinch(_ size: CGSize) -> some Gesture {
        MagnifyGesture()
            .onChanged { pinch in
                let start = held ?? eye(size)
                if held == nil { held = start }
                let whole = Lens.whole(size)
                let eye = Eye(latitude: start.latitude, longitude: start.longitude, zoom: max(whole, min(12.5, start.zoom + log2(pinch.magnification))))
                fly(from: eye, to: eye, 0)
            }
            .onEnded { _ in held = nil }
    }

    /// The nearest stop to the finger.
    private func tap(_ at: CGPoint, _ size: CGSize) {
        let lens = Lens(eye: eye(size), size: size)
        let near = pins.compactMap { pin in
            lens.point(pin.point).map { (pin.id, hypot($0.x - at.x, $0.y - (pin.id == chosen ? 20 : 0) - at.y)) }
        }.min { $0.1 < $1.1 }
        if let near, near.1 < 32 { choose?(near.0) }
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

    /// What they play on, in the colours of our courts: Roland-Garros, Wimbledon and, for every hard court, the US Open.
    var color: Color {
        switch tournament.court.id.surface {
        case .clay: Theme[.clay].court(.light)
        case .grass: Theme[.wimbledon].court(.light)
        case .hard: Theme[.usopen].court(.light)
        }
    }
}

/// The colours of the stops, in words.
struct SurfaceLegend: View {
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Space.card) { names }
            VStack(alignment: .leading, spacing: 4) { names }
        }
        .font(.footnote)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private var names: some View {
        name(.tourHard, .usopen)
        name(.tourClay, .clay)
        name(.tourGrass, .wimbledon)
    }

    private func name(_ name: LocalizedStringResource, _ court: Theme.ID) -> some View {
        HStack(spacing: 6) {
            Circle().fill(Theme[court].court(.light)).stroke(.white, lineWidth: 2).frame(width: 11, height: 11)
            Text(name)
        }
    }
}

// MARK: - The camera

/// Over which point the camera is, and how near: a radian of ground is 2^zoom points on the screen.
private struct Eye: Equatable {
    var latitude, longitude, zoom: Double

    func moved(by: CGSize, whole: Double) -> Eye {
        let degrees = 180 / .pi / exp2(zoom), limit = zoom < whole + 1 ? 40.0 : 65
        let to = max(-limit, min(limit, latitude + by.height * degrees))
        return Eye(latitude: to, longitude: longitude - by.width * degrees / cos(latitude * .pi / 180), zoom: zoom)
    }
}

/// From one point to another by the shortest way. A long one goes up, then down.
private struct Flight {
    let from, to: Eye
    let start: Date
    let seconds: Double
    let curve: UnitCurve

    func progress(at now: Date) -> Double { seconds > 0 ? curve.value(at: min(1, max(0, now.timeIntervalSince(start) / seconds))) : 1 }

    func eye(at now: Date) -> Eye {
        let t = progress(at: now)
        let east = remainder(to.longitude - from.longitude, 360), north = to.latitude - from.latitude
        let up = min(1.6, hypot(east, north) / 35) * max(0, min(1, min(from.zoom, to.zoom) - 8.6))
        return Eye(
            latitude: from.latitude + north * t, longitude: from.longitude + east * t,
            zoom: from.zoom + (to.zoom - from.zoom) * t - up * 4 * t * (1 - t)
        )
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
    private static func radius(_ size: CGSize) -> Double { min(size.width * 0.44, size.height * 0.46) }

    init(eye: Eye, size: CGSize) {
        self.eye = eye
        self.size = size
        focal = Self.focal(size)
        altitude = focal / exp2(eye.zoom)
    }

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
                SatelliteMap(lens: lens, loaded: $loaded)
                    .saturation(1.25)
                    .overlay { Color(hex: 0x1d4f9a).opacity(0.3 * whole).blendMode(.plusLighter).allowsHitTesting(false) } // our blue, by night too
                    .opacity(loaded ? 1 : 0).animation(.smooth(duration: 0.6), value: loaded)
                edge.opacity(whole)
                Route(legs: legs, tip: tip, lens: lens)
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
                let at = lens.point(pin.point)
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
            guard let at = lens.point(pin.point), !list.contains(where: { abs($0.x - at.x) < 50 && abs($0.y - at.y) < 42 }) else { continue }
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

/// The earth as Apple shows it, by day and by night, with its names in the language of the phone. The camera is ours.
private struct SatelliteMap: UIViewRepresentable {
    let lens: Lens
    @Binding var loaded: Bool

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        let look = MKHybridMapConfiguration(elevationStyle: .realistic)
        look.pointOfInterestFilter = .excludingAll
        map.preferredConfiguration = look
        (map.isScrollEnabled, map.isZoomEnabled, map.isRotateEnabled, map.isPitchEnabled, map.showsCompass) = (false, false, false, false, false)
        map.insetsLayoutMarginsFromSafeArea = false
        map.delegate = context.coordinator
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        // Apple's name and its legal link, where the ball is wide enough for them in every language. The same margins on both sides: they
        // move the centre too.
        let side = lens.size.width / 2 - 92, end = max(8, lens.centre.y - sqrt(max(0, pow(lens.radius, 2) - 84 * 84)) + 6)
        map.layoutMargins = UIEdgeInsets(top: end, left: side, bottom: end, right: side)
        map.camera = lens.camera
    }

    func makeCoordinator() -> Watcher { Watcher { loaded = true } }

    final class Watcher: NSObject, MKMapViewDelegate {
        let ready: () -> Void
        init(ready: @escaping () -> Void) { self.ready = ready }

        func mapViewDidFinishLoadingMap(_ map: MKMapView) { ready() }
        func mapViewDidFinishRenderingMap(_ map: MKMapView, fullyRendered: Bool) { if fullyRendered { ready() } }
    }
}

// MARK: - The finger

/// A finger that goes sideways turns the globe; up or down, it scrolls the page.
private struct Turn: UIGestureRecognizerRepresentable {
    enum Pan { case began, moved(CGSize), ended(CGSize, speed: CGSize) }

    let enabled: Bool
    let action: (Pan) -> Void

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        return pan
    }

    func updateUIGestureRecognizer(_ pan: UIPanGestureRecognizer, context: Context) { pan.isEnabled = enabled }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        func size(_ point: CGPoint) -> CGSize { CGSize(width: point.x, height: point.y) }
        let by = size(pan.translation(in: pan.view))
        switch pan.state {
        case .began: action(.began)
        case .changed: action(.moved(by))
        case .ended: action(.ended(by, speed: size(pan.velocity(in: pan.view))))
        case .cancelled, .failed: action(.ended(by, speed: .zero))
        default: break
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Sideways { Sideways() }

    final class Sideways: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return true }
            let speed = pan.velocity(in: pan.view)
            return abs(speed.x) > abs(speed.y)
        }
    }
}

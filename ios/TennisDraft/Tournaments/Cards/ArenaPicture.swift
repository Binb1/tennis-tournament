import Accelerate
import ImageIO
import SwiftUI
import UIKit

/// A picture of an arena, drawn (or made from its files) once on another thread, then only moved. Cards ask for what they show and no more.
nonisolated struct ArenaPicture: Hashable {
    enum Layer { case stadium, crowd, standing }

    let arena: Arena
    let night: Bool
    var layer = Layer.stadium
    /// The size, 1 for a court 212 points wide, or the width of a photo, or a metre of a flat one; and the turn, 0 for an upright court.
    let points, degrees: Double
    /// The part to draw, from the centre of the court.
    let part: CGRect
    /// The pixels of a point on this screen.
    let scale: Double

    var pixels: (width: Int, height: Int) { (Int((part.width * scale).rounded()), Int((part.height * scale).rounded())) }
}

/// The finished pictures, 96 MB at most. The system empties it when memory is short.
@MainActor enum ArenaPictures {
    private static let cache = { let cache = NSCache<NSString, UIImage>(); cache.totalCostLimit = 96 << 20; return cache }()
    /// The ready-made ones do not wait for the drawings.
    private static let press = ArenaPress(), photos = ArenaPress()

    static func ready(_ picture: ArenaPicture) -> UIImage? { cache.object(forKey: key(picture)) }

    @discardableResult static func image(_ picture: ArenaPicture) async -> UIImage {
        if let image = ready(picture) { return image }
        let image = await (picture.arena.isDrawn ? press : photos).draw(picture, ArenaPaint(picture.arena.court, night: picture.night))
        cache.setObject(image, forKey: key(picture), cost: Int(image.size.width * image.size.height * image.scale * image.scale * 4))
        return image
    }

    /// For `StandingCrowd`: not kept, it is large.
    static func crowd(_ picture: ArenaPicture) async -> UIImage? { await photos.crowd(picture) }

    private static func key(_ picture: ArenaPicture) -> NSString { "\(picture.hashValue)" as NSString }
}

/// A theme's colours as numbers, to mix and draw away from the main thread.
nonisolated struct ArenaPaint: Sendable {
    struct Ink: Sendable {
        let r, g, b: Double
        func mix(_ other: Ink, _ by: Double) -> Ink { Ink(r: r + (other.r - r) * by, g: g + (other.g - g) * by, b: b + (other.b - b) * by) }
        func cg(_ alpha: Double = 1) -> CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: alpha) }
        static let white = Ink(r: 1, g: 1, b: 1), black = Ink(r: 0, g: 0, b: 0)
    }

    let court, surround, wall, stands: Ink
    let people: [Ink]
    let night: Bool

    @MainActor init(_ id: Theme.ID, night: Bool) {
        let theme = Theme[id], scheme: ColorScheme = night ? .dark : .light
        func ink(_ color: Color) -> Ink {
            let c = color.resolve(in: EnvironmentValues())
            return Ink(r: Double(c.red), g: Double(c.green), b: Double(c.blue))
        }
        court = ink(theme.court(scheme))
        surround = ink(theme.surround(scheme))
        wall = ink(theme.wall(scheme))
        stands = id == .usopen ? court : surround
        people = StadiumLook[id].standing.map(ink)
        self.night = night
    }

    /// The stands, lighter or darker.
    func tone(_ by: Double) -> CGColor { stands.mix(by < 0 ? .black : .white, abs(by)).cg() }
}

/// On the card, of all that is drawn next. The sun is at the top left.
private nonisolated func shadow(_ points: Double, night: Bool, in c: CGContext) {
    c.setShadow(offset: CGSize(width: 5 * points + 1, height: 16 * points + 1.5), blur: 20 * points + 2, color: ArenaPaint.Ink.black.cg(night ? 0.7 : 0.5))
}

private actor ArenaPress {
    private func renderer(_ picture: ArenaPicture) -> UIGraphicsImageRenderer {
        let format = UIGraphicsImageRendererFormat()
        format.scale = picture.scale
        format.opaque = false
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: picture.part.size, format: format)
    }
    /// The bowl of the last picture: the crowd of a stadium is drawn just after it.
    private var last: (arena: Arena, bowl: Bowl)?

    func draw(_ picture: ArenaPicture, _ paint: ArenaPaint) -> UIImage {
        if let photo = picture.arena.photo { return self.photo(picture, photo) }
        if let flat = picture.arena.flat {
            let small = file("\(flat.key)-\(picture.degrees == ArenaFlat.row ? "row" : "large")")?.reduced(width: picture.pixels.width, height: picture.pixels.height)
            return small.map { UIImage(cgImage: $0, scale: picture.scale, orientation: .up) } ?? UIImage()
        }
        let known = last?.arena == picture.arena ? last?.bowl : nil
        let bowl = known ?? Bowl(pit: picture.arena.pit, tiers: picture.arena.tiers, scale: Arena.scale)
        last = (picture.arena, bowl)
        return renderer(picture).image { context in
            ArenaDrawing(picture: picture, paint: paint, bowl: bowl, c: context.cgContext).draw()
        }
    }

    /// Reduced once, to the very pixels it is shown on, with the shadow of the drawn ones.
    private func photo(_ picture: ArenaPicture, _ photo: ArenaPhoto) -> UIImage {
        // In pixels, around the centre of the stadium.
        let unit = picture.points * picture.scale, box = photo.picture
        let x = (-picture.part.minX * picture.scale + (box.minX - 0.5) * unit).rounded(), y = (-picture.part.minY * picture.scale + (box.minY - photo.height / 2) * unit).rounded()
        guard let small = file("\(picture.arena.court.rawValue)-\(picture.layer == .standing ? "wave" : "live")")?.reduced(width: Int((box.width * unit).rounded()), height: Int((box.height * unit).rounded())) else { return UIImage() }
        return renderer(picture).image { context in
            if picture.layer != .standing { shadow(picture.points / 640, night: false, in: context.cgContext) }
            UIImage(cgImage: small, scale: picture.scale, orientation: .up).draw(at: CGPoint(x: x / picture.scale, y: y / picture.scale))
        }
    }

    /// Everyone standing and, under it, who is at each pixel: in one image, a shader takes only one. The numbers of the map are never mixed.
    func crowd(_ picture: ArenaPicture) -> UIImage? {
        let (width, height) = picture.pixels
        guard let flat = picture.arena.flat, let up = file("\(flat.key)-up")?.reduced(width: width, height: height), let map = file("\(flat.key)-map"),
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let c = CGContext(data: nil, width: width, height: 2 * height, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        c.interpolationQuality = .none
        c.draw(up, in: CGRect(x: 0, y: height, width: width, height: height))
        c.draw(map, in: CGRect(x: 0, y: 0, width: width, height: height))
        return c.makeImage().map { UIImage(cgImage: $0, scale: picture.scale, orientation: .up) }
    }

    private func file(_ name: String) -> CGImage? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "webp"), let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }
}

private nonisolated extension CGImage {
    /// By Lanczos: Core Graphics and ImageIO make it softer. On one core, to leave the others to the scrolling.
    func reduced(width: Int, height: Int) -> CGImage? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let format = vImage_CGImageFormat(bitsPerComponent: 8, bitsPerPixel: 32, colorSpace: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue)),
              var large = try? vImage_Buffer(cgImage: self, format: format) else { return nil }
        defer { large.free() }
        guard var small = try? vImage_Buffer(width: width, height: height, bitsPerPixel: 32) else { return nil }
        defer { small.free() }
        vImageScale_ARGB8888(&large, &small, nil, vImage_Flags(kvImageHighQualityResampling | kvImageDoNotTile))
        return try? small.createCGImage(format: format)
    }
}

private nonisolated struct ArenaDrawing {
    let picture: ArenaPicture
    let paint: ArenaPaint
    let bowl: Bowl
    let c: CGContext

    private var points: Double { picture.points }

    func draw() {
        switch picture.layer {
        case .stadium: stadium()
        case .crowd: turned { people(calm: 0.26, size: 1.12) }
        case .standing: turned { people(calm: 0, size: 1.5, up: 3.4) }
        }
    }

    /// Draws in the units of the bowl, turned, from the centre of its court; moved on the screen by some points.
    private func turned(dx: Double = 0, dy: Double = 0, _ body: () -> Void) {
        c.saveGState()
        c.translateBy(x: -picture.part.minX + dx, y: -picture.part.minY + dy)
        c.rotate(by: picture.degrees * .pi / 180)
        c.scaleBy(x: bowl.scale * points, y: bowl.scale * points)
        body()
        c.restoreGState()
    }

    /// Of the screen, in the units of the turned bowl.
    private func moved(_ dx: Double, _ dy: Double) -> CGAffineTransform {
        let turn = picture.degrees * .pi / 180, unit = bowl.scale * points
        return CGAffineTransform(translationX: (cos(turn) * dx + sin(turn) * dy) / unit, y: (cos(turn) * dy - sin(turn) * dx) / unit)
    }

    private func fill(_ path: CGPath, _ color: CGColor, evenOdd: Bool = false) {
        c.addPath(path)
        c.setFillColor(color)
        c.fillPath(using: evenOdd ? .evenOdd : .winding)
    }

    private func stroke(_ path: CGPath, _ color: CGColor, _ width: Double, dash: [CGFloat] = [], phase: CGFloat = 0, join: CGLineJoin = .miter) {
        c.addPath(path)
        c.setStrokeColor(color)
        c.setLineWidth(width)
        c.setLineJoin(join)
        c.setLineDash(phase: phase, lengths: dash)
        c.strokePath()
    }

    private func clipped(_ path: CGPath, evenOdd: Bool = false, _ body: () -> Void) {
        c.saveGState()
        c.addPath(path)
        c.clip(using: evenOdd ? .evenOdd : .winding)
        body()
        c.restoreGState()
    }

    // MARK: The stadium

    private func stadium() {
        let tiers = bowl.tiers, small = points < 0.2
        let join: CGLineJoin = picture.arena.pit.facets == nil ? .round : .miter
        let floors = CGMutablePath()
        tiers.forEach { floors.addPath($0.floor.cgPath) }
        // Its whole outline, rim included, without the holes.
        let solid = floors.union(floors.copy(strokingWithWidth: 2 * Bowl.rim, lineCap: .butt, lineJoin: join, miterLimit: 10))
        let ground = solid.union(bowl.outline(Bowl.wall + 2).cgPath)

        // Its shadow, then its outer wall, from the ground up.
        let height = max(2, 13 * points)
        shadow(points, night: paint.night, in: c)
        turned(dx: height * 0.35, dy: height) { fill(ground, paint.tone(-0.6)) }
        c.setShadow(offset: .zero, blur: 0, color: nil)
        for step in stride(from: height, to: 0, by: -0.5) { turned(dx: step * 0.35, dy: step) { fill(ground, paint.tone(-0.6)) } }

        turned {
            fill(solid, paint.tone(0.42))
            if !small { clipped(solid) { stroke(solid, paint.tone(0.62), 2.4 / points) } }
            for (index, tier) in tiers.enumerated().reversed() {
                let up = 0.09 * Double(index), floor = tier.floor.cgPath, seats = tier.seats.cgPath
                fill(floor, paint.tone(0.32), evenOdd: true)
                var shade = moved(4 * points, 9 * points)
                if let shadow = seats.copy(using: &shade) { clipped(floor, evenOdd: true) { fill(shadow, ArenaPaint.Ink.black.cg(0.34), evenOdd: true) } }
                fill(seats, paint.tone(-0.46 + up), evenOdd: true)
                clipped(seats, evenOdd: true) {
                    for row in tier.rows { stroke(bowl.outline(row).cgPath, paint.tone(-0.22 + up), 5.6, dash: small ? [] : [6, 1.6]) }
                }
                stroke(tier.stairs.cgPath, paint.tone(0.3), Bowl.stair)
                if !small { stroke(tier.stairs.cgPath, paint.tone(-0.12), Bowl.stair, dash: [1.4, 3], phase: -3) }
            }
            if !small { for tier in tiers { stroke(tier.doors.cgPath, paint.tone(-0.68), 11) } }
            people(calm: 0.42, size: 1)
            floor()
            roof(solid)
        }
    }

    private func floor() {
        fill(bowl.outline(Bowl.wall + 2).cgPath, ArenaPaint.Ink.white.cg(0.88))
        fill(bowl.outline(Bowl.wall).cgPath, paint.wall.cg())
        let pit = bowl.outline(0).cgPath
        fill(pit, paint.surround.mix(.black, 0.12).cg())
        let u = 1 / bowl.scale, w = Bowl.court.width / 2 * u * Arena.courtSize, h = Bowl.court.height / 2 * u * Arena.courtSize, side = 0.75 * w, service = 0.539 * h
        fill(CGPath(rect: CGRect(x: -w, y: -h, width: 2 * w, height: 2 * h), transform: nil), paint.court.mix(.white, 0.06).cg())
        let metre = w / CourtSurface.half.width // in the units of the bowl
        clipped(pit) {
            c.scaleBy(x: metre, y: metre)
            CourtSurface(kind: picture.arena.court.surface, court: paint.court, night: paint.night, metre: metre * bowl.scale * points, degrees: picture.degrees, c: c).draw()
        }
        // The shade of the stands on it.
        var move = moved(9 * points, 17 * points)
        if let sun = pit.copy(using: &move) { fill(pit.subtracting(sun), ArenaPaint.Ink.black.cg(0.26)) }

        let line = (points < 0.2 ? 0.7 : points < 0.4 ? 1 : 1.9 * max(1, points / 0.7)) / points * u
        let net = CGMutablePath(), post = w + 9 * u
        net.addLines(between: [CGPoint(x: -post, y: 0), CGPoint(x: post, y: 0)])
        var fall = moved(2.5 * points, 7 * points)
        if let shadow = net.copy(using: &fall) { stroke(shadow, ArenaPaint.Ink.black.cg(0.3), 1.6 * line) }
        // Last, with nothing on them: the same white on every court, by day and by night.
        let lines = CGMutablePath(), white = ArenaPaint.Ink.white.cg()
        lines.addRect(CGRect(x: -w, y: -h, width: 2 * w, height: 2 * h))
        for x in [-side, side] { lines.addLines(between: [CGPoint(x: x, y: -h), CGPoint(x: x, y: h)]) }
        for y in [-service, service] { lines.addLines(between: [CGPoint(x: -side, y: y), CGPoint(x: side, y: y)]) }
        lines.addLines(between: [CGPoint(x: 0, y: -service), CGPoint(x: 0, y: service)])
        stroke(lines, white, line)
        stroke(net, white, 1.35 * line)
    }

    /// A light canopy over the last rows, and its shadow on the stands.
    private func roof(_ solid: CGPath) {
        guard picture.arena.roof != .none, let last = bowl.tiers.last?.rows.last else { return }
        let inner = roofEdge, outer = last + 8.8 + Bowl.rim * 0.7
        let band = bowl.outline(outer).cgPath.subtracting(bowl.outline(inner).cgPath)
        var part = band
        if picture.arena.roof == .sides {
            let pit = bowl.outline(0).boundingRect, reach = CGMutablePath()
            for x in [pit.minX - 400, pit.maxX] { reach.addRect(CGRect(x: x, y: pit.midY - pit.height * Self.sideRoof, width: 400, height: 2 * pit.height * Self.sideRoof)) }
            part = band.intersection(reach)
        }
        var move = moved(3 * points, 9 * points)
        if let shadow = part.copy(using: &move) { clipped(solid.subtracting(bowl.outline(Bowl.wall).cgPath)) { fill(shadow, ArenaPaint.Ink.black.cg(0.38)) } }
        fill(part, paint.tone(0.7))
        clipped(part) {
            stroke(bowl.outline((inner + outer) / 2).cgPath, paint.tone(0.46), outer - inner + 4, dash: [2.2, points < 0.2 ? 60 : 30])
            stroke(part, paint.tone(0.88), 1.6 / points)
        }
    }

    // MARK: The crowd

    /// Everyone in their seats, `calm` in the colour of the stands; or on their feet, for the wave. In a small picture there
    /// are fewer people, as large as they must be to be seen as people.
    private func people(calm: Double, size: Double, up: Double = 0) {
        // Under the roof, nobody shows.
        let seats = CGMutablePath(), covered = covered(), unit = bowl.scale * points
        bowl.tiers.forEach { seats.addPath($0.floor.cgPath) }
        clipped(seats) {
            let people = paint.people.map { _ in CGMutablePath() }
            let apart = 1.5 / unit, least = 0.55 / unit
            var taken: [SIMD2<Int32>: [CGPoint]] = [:]
            /// Whether nobody is near.
            func free(_ x: Double, _ y: Double) -> Bool {
                guard apart > 7 else { return true }
                let cell = SIMD2(Int32((x / apart).rounded(.down)), Int32((y / apart).rounded(.down)))
                for dx in -1...1 { for dy in -1...1 where taken[cell &+ SIMD2(Int32(dx), Int32(dy))]?.contains(where: { hypot($0.x - x, $0.y - y) < apart }) == true { return false } }
                taken[cell, default: []].append(CGPoint(x: x, y: y))
                return true
            }
            for seat in bowl.seats where !covered(seat) && free(seat.x, seat.y) {
                let r = max(seat.radius, least) * size, x = seat.x + seat.out.dx * up, y = seat.y + seat.out.dy * up
                people[seat.person].addEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
            }
            for (path, ink) in zip(people, paint.people) { fill(path, ink.mix(paint.stands, calm).cg()) }
        }
    }

    /// Whether a seat is under the roof.
    private func covered() -> (Bowl.Seat) -> Bool {
        guard picture.arena.roof != .none else { return { _ in false } }
        let inside = bowl.outline(roofEdge).cgPath, reach = bowl.outline(0).boundingRect.height * Self.sideRoof, sides = picture.arena.roof == .sides
        return { seat in (!sides || abs(seat.y) < reach) && !inside.contains(CGPoint(x: seat.x, y: seat.y)) }
    }

    /// How far from the pit the roof starts: it covers the last rows.
    private var roofEdge: Double {
        let rows = bowl.tiers.reduce(0) { $0 + $1.rows.count }
        return (bowl.tiers.last?.rows.last ?? 0) - (rows > 6 ? 2.4 : 0.7) * 8.8
    }
    /// How far a side roof goes, from the net, in heights of the pit.
    private static let sideRoof = 0.36
}

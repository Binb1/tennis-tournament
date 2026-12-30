import UIKit

/// What a court is made of, seen from above: sanded acrylic, brushed clay or mown grass. In metres from the centre of the
/// court, over its colours and under its lines, out to the wall. The marks grow as the court gets smaller, and the finest
/// go: at their true size nobody would see them. Always the same marks: nothing is left to chance between two launches.
nonisolated struct CourtSurface {
    let kind: Theme.ID.Surface
    let court: ArenaPaint.Ink
    /// Points of the screen in one metre, and the turn of the court on it.
    let metre, degrees: Double
    let c: CGContext

    /// From the centre of the court to its lines, and to the wall.
    static let half = CGSize(width: 5.485, height: 11.885)
    private static let wall = CGSize(width: 8.7, height: 20)

    #if DEBUG
    /// `-court 1`, `2` or `3`: subtle, marked, strong; 0 for plain colours.
    static let level = UserDefaults.standard.object(forKey: "court") == nil ? 2 : UserDefaults.standard.integer(forKey: "court")
    #else
    static let level = 2
    #endif
    private var strength: Double { [0, 0.5, 1, 1.75][Self.level] }
    /// A small card: only what is large.
    private var small: Bool { metre < 3 }

    func draw() {
        guard strength > 0 else { return }
        c.saveGState()
        switch kind {
        case .hard: hard()
        case .clay: clay()
        case .grass: grass()
        }
        c.restoreGState()
    }

    // MARK: Hard: even and matt, a little lighter where the players stand, with a sheen

    private func hard() {
        var luck = Random()
        let worn = court.mix(.white, 0.34)
        for _ in 0..<60 {
            let light = luck.next() < 0.5, size = 1.6 + 2.4 * luck.next()
            blob(luck.next(-Self.wall.width, Self.wall.width), luck.next(-Self.wall.height, Self.wall.height), size, size * 1.4, light ? worn : .black, 0.055)
        }
        for end in [-1.0, 1] {
            blob(0, end * (Self.half.height - 0.6), 6.4, 2.6, worn, 0.25)
            blob(0, end * (Self.half.height + 0.1), 4.8, 1.1, worn, 0.13)
            dust(small ? 30 : 150, 0, end * (Self.half.height - 0.1), 2.6, 0.8, worn, 0.14, &luck)
        }
        sheen(0.07)
        grain("Background-grain", 0.34)
    }

    // MARK: Clay: brushed by the net that is dragged round it, dry and scuffed behind the baselines

    private func clay() {
        var luck = Random()
        let pale = court.mix(ArenaPaint.Ink(r: 1, g: 0.80, b: 0.62), 0.6), deep = court.mix(.black, 0.55)
        // The sweeps, one inside the other. They turn behind the baselines; the last ones just go up and down.
        let step = max(0.24, 0.75 / metre), floor = CGRect(x: -Self.wall.width, y: -18.7, width: 2 * Self.wall.width, height: 37.4)
        for inset in stride(from: 0.1, to: Self.wall.width, by: step) {
            let box = floor.insetBy(dx: inset, dy: inset * 0.75), sweep = CGMutablePath()
            if inset < 4.6 {
                sweep.addRoundedRect(in: box, cornerWidth: 4, cornerHeight: 4)
            } else {
                for x in [box.minX, box.maxX] { sweep.addLines(between: [CGPoint(x: x, y: -13 - luck.next()), CGPoint(x: x, y: 13 + luck.next())]) }
            }
            c.setLineDash(phase: 60 * luck.next(), lengths: [8 + 14 * luck.next(), 1 + 5 * luck.next()])
            stroke(sweep, luck.next() < 0.5 ? pale : deep, 0.05 + 0.14 * luck.next(), step * (0.6 + 0.8 * luck.next()))
        }
        c.setLineDash(phase: 0, lengths: [])
        for end in [-1.0, 1] {
            blob(0, end * (Self.half.height + 0.8), 6, 2.6, pale, 0.34)
            dust(small ? 40 : 220, 0, end * (Self.half.height + 0.8), 2.6, 0.9, pale, 0.2, &luck)
            dust(small ? 20 : 90, 0, end * 6.4, 2.6, 1.4, pale, 0.12, &luck)
            for _ in 0..<(small ? 3 : 7) {
                let x = luck.bell(0, 2.6), y = end * (Self.half.height + luck.bell(0.6, 0.6)), long = 1 + 0.8 * luck.next(), lean = luck.bell(0, 0.3)
                skid(x, y + 0.17, long, lean, deep, 0.32)
                skid(x, y, long, lean, pale, 0.44)
            }
        }
        grain("Background-grain-clay", 0.5)
    }

    // MARK: Grass: mown in stripes, worn to straw along the baselines

    private func grass() {
        var luck = Random()
        let light = ArenaPaint.Ink(r: 0.86, g: 1, b: 0.55), straw = ArenaPaint.Ink(r: 0.80, g: 0.77, b: 0.52), earth = ArenaPaint.Ink(r: 0.60, g: 0.51, b: 0.34)
        // One stripe in each alley, six between them.
        let width = 2 * Self.half.width / 8
        for i in -7..<7 {
            c.setFillColor(i.isMultiple(of: 2) ? light.cg(0.13 * strength) : ArenaPaint.Ink.black.cg(0.13 * strength))
            c.fill(CGRect(x: Double(i) * width, y: -Self.wall.height, width: width, height: 2 * Self.wall.height))
        }
        for end in [-1.0, 1] {
            let y = end * Self.half.height
            blob(0, y, 5.4, 1.7, straw, 0.34)
            for side in [-1.0, 1] { blob(side * 1.9, y + end * 0.2, 2.2, 0.95, earth, 0.46) }
            dust(small ? 60 : 340, 0, y, 2.5, 0.75, straw, 0.22, &luck)
            dust(small ? 20 : 150, 0, y + end * 0.2, 2.1, 0.5, earth, 0.24, &luck)
        }
        grain("Background-grain-grass", 0.46, along: true)
    }

    // MARK: The marks

    /// A soft patch.
    private func blob(_ x: Double, _ y: Double, _ width: Double, _ height: Double, _ ink: ArenaPaint.Ink, _ alpha: Double) {
        let colors = [1, 0.75, 0.3, 0].map { ink.cg(min(alpha * strength, 1) * $0) } as CFArray
        guard let fade = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors, locations: [0, 0.35, 0.7, 1]) else { return }
        c.saveGState()
        c.translateBy(x: x, y: y)
        c.scaleBy(x: width, y: height)
        c.drawRadialGradient(fade, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1, options: [])
        c.restoreGState()
    }

    /// Specks, thicker in the middle.
    private func dust(_ count: Int, _ x: Double, _ y: Double, _ width: Double, _ height: Double, _ ink: ArenaPaint.Ink, _ alpha: Double, _ luck: inout Random) {
        c.setFillColor(ink.cg(min(alpha * strength, 1)))
        for _ in 0..<count {
            let size = max(0.1, 0.4 / metre) * (0.7 + luck.next()), long = size * (1 + 1.2 * luck.next())
            c.fillEllipse(in: CGRect(x: luck.bell(x, width) - long / 2, y: luck.bell(y, height) - size / 2, width: long, height: size))
        }
    }

    /// A foot that slid, sideways.
    private func skid(_ x: Double, _ y: Double, _ long: Double, _ lean: Double, _ ink: ArenaPaint.Ink, _ alpha: Double) {
        let path = CGMutablePath(), dx = long / 2 * cos(lean), dy = long / 2 * sin(lean)
        path.move(to: CGPoint(x: x - dx, y: y - dy))
        path.addQuadCurve(to: CGPoint(x: x + dx, y: y + dy), control: CGPoint(x: x + dy * 0.5, y: y - long * 0.12))
        stroke(path, ink, alpha, max(0.13, 0.65 / metre))
    }

    private func stroke(_ path: CGPath, _ ink: ArenaPaint.Ink, _ alpha: Double, _ width: Double) {
        c.addPath(path)
        c.setLineCap(.round)
        c.setLineWidth(width)
        c.setStrokeColor(ink.cg(min(alpha * strength, 1)))
        c.strokePath()
    }

    /// The sun is at the top left of the screen.
    private func sheen(_ alpha: Double) {
        guard let fade = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [ArenaPaint.Ink.white.cg(alpha * strength), ArenaPaint.Ink.white.cg(0)] as CFArray, locations: [0, 1]) else { return }
        onScreen { c.drawLinearGradient(fade, start: CGPoint(x: -14 * metre, y: -9 * metre), end: CGPoint(x: 7 * metre, y: 6 * metre), options: .drawsBeforeStartLocation) }
    }

    /// A tile that leaves the colour as it is where it is middle grey. Finer on a small court. `along`: its
    /// strokes follow the court.
    private func grain(_ name: String, _ alpha: Double, along: Bool = false) {
        let side = 192 * min(max(metre / 5, 0.6), 1.2)
        guard let tile = UIImage(named: name)?.cgImage else { return }
        onScreen {
            if along { c.rotate(by: .pi / 2) }
            c.setBlendMode(.overlay)
            c.setAlpha(min(alpha * pow(strength, 0.7), 1))
            c.draw(tile, in: CGRect(x: 0, y: 0, width: side, height: side), byTiling: true)
        }
    }

    /// In points of the screen, from the centre of the court.
    private func onScreen(_ body: () -> Void) {
        c.saveGState()
        c.scaleBy(x: 1 / metre, y: 1 / metre)
        c.rotate(by: -degrees * .pi / 180)
        body()
        c.restoreGState()
    }
}

private nonisolated extension Random {
    mutating func next(_ from: Double, _ to: Double) -> Double { from + (to - from) * next() }
    /// Around a middle, seldom far from it.
    mutating func bell(_ middle: Double, _ spread: Double) -> Double { middle + (next() + next() + next() + next() - 2) * 1.73 * spread }
}

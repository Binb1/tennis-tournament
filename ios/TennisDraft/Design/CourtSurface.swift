import UIKit

/// What a court is made of, seen from above: plain acrylic, powdery clay just swept, or mown and worn grass. In metres
/// from the centre of the court, out to the wall. Always the same: nothing is left to chance between two launches.
nonisolated struct CourtSurface {
    let kind: Theme.ID.Surface
    let court: ArenaPaint.Ink
    let night: Bool
    /// Points of the screen in one metre, and the turn of the court on it.
    let metre, degrees: Double
    let c: CGContext

    /// From the centre of the court to its lines, and past the wall.
    static let half = CGSize(width: 5.485, height: 11.885)
    private static let wall = CGSize(width: 9.6, height: 20)

    private var small: Bool { metre < 3 }

    func draw() {
        switch kind {
        case .hard: break
        case .clay: clay()
        case .grass: grass()
        }
    }

    // MARK: Clay: one powdery ground, damp here and dry there, swept by the net

    /// Brick dust: a little more ochre than the card.
    private var ground: ArenaPaint.Ink { court.mix(ArenaPaint.Ink(r: 0.78, g: 0.50, b: 0.32).mix(.black, night ? 0.28 : 0), 0.28) }
    private var dry: ArenaPaint.Ink { ground.mix(ArenaPaint.Ink(r: 0.95, g: 0.77, b: 0.55).mix(.black, night ? 0.28 : 0), 0.62) }
    private var damp: ArenaPaint.Ink { ground.mix(ArenaPaint.Ink(r: 0.42, g: 0.14, b: 0.05), 0.55) }

    private func clay() {
        var luck = Random()
        // One matter up to the wall; the court is only a little drier.
        c.setFillColor(ground.mix(damp, 0.2).cg())
        c.fill(CGRect(x: -Self.wall.width, y: -Self.wall.height, width: 2 * Self.wall.width, height: 2 * Self.wall.height))
        c.setFillColor(ground.cg())
        c.fill(CGRect(x: -Self.half.width, y: -Self.half.height, width: 2 * Self.half.width, height: 2 * Self.half.height))
        for n in 0..<26 {
            let size = 2.2 + 3 * luck.next()
            blob(luck.next(-9, 9), luck.next(-18, 18), size, size * 1.6, n.isMultiple(of: 2) ? damp : dry, 0.09)
        }
        // The passes of the net, side by side: broad, and only just seen. The outer ones turn at the ends, the others are lost there.
        for (n, x) in stride(from: -8.1, through: 8.2, by: 1.35).enumerated() where !small {
            let ink = n.isMultiple(of: 2) ? dry : damp, faint = 0.022 * luck.next(0.6, 1.4)
            for half in stride(from: 0.1, to: 0.85, by: 0.1) { pass(x + luck.bell(0, 0.1), half, ink, faint) }
        }
        for (inset, ink) in [(0.9, dry), (2.4, damp)] where !small {
            let turn = CGPath(roundedRect: CGRect(x: -8.7, y: -18.4, width: 17.4, height: 36.8).insetBy(dx: inset, dy: inset), cornerWidth: 5, cornerHeight: 5, transform: nil)
            for width in [0.3, 0.7, 1.1, 1.5] { stroke(turn, ink, 0.022, width) }
        }
        for end in [-1.0, 1] {
            // Where they have run, the dust is a little drier.
            for _ in 0..<9 { blob(luck.bell(0, 2.4), end * (Self.half.height + luck.bell(1.2, 0.5)), 2.4 + 1.6 * luck.next(), 1.2 + 0.6 * luck.next(), dry, 0.055) }
            if !small { traces(end, &luck) }
        }
    }

    /// A few short slides behind the baseline, as thin as the brush of the net leaves them.
    private func traces(_ end: Double, _ luck: inout Random) {
        for n in 0..<8 {
            let long = luck.next(0.7, 1.5), x = (Double(n) - 3.5) * 1.15 + luck.bell(0, 0.3), bend = luck.bell(0, 0.04) * long
            turned(x, end * (Self.half.height + luck.next(0.5, 1.9)), end * x * 0.05 + luck.bell(0, 0.08)) {
                for line in 0..<4 { streak(long * luck.next(0.3, 1), Double(line) * max(0.05, 0.3 / metre), bend, max(0.045, 0.3 / metre), dry, luck.next(0.09, 0.235)) }
            }
        }
    }

    // MARK: Grass: mown in stripes, worn to dry earth along the baselines

    private func grass() {
        var luck = Random()
        let light = ArenaPaint.Ink(r: 0.86, g: 1, b: 0.55), shade = night ? 0.28 : 0
        // One stripe in each alley, six between them.
        let width = 2 * Self.half.width / 8
        for i in -7..<7 {
            c.setFillColor(i.isMultiple(of: 2) ? light.cg(0.13) : ArenaPaint.Ink.black.cg(0.13))
            c.fill(CGRect(x: Double(i) * width, y: -Self.wall.height, width: width, height: 2 * Self.wall.height))
        }
        nap()
        // Tuft after tuft: no patch has an edge, and grass is left everywhere between them.
        let straw = ArenaPaint.Ink(r: 0.66, g: 0.62, b: 0.40).mix(.black, shade), earth = ArenaPaint.Ink(r: 0.60, g: 0.52, b: 0.35).mix(.black, shade)
        let wide = max(0.05, 0.36 / metre), long = max(0.15, 0.6 / metre)
        for end in [-1.0, 1] {
            // Clumps, so that the edge is broken: dense in the middle and just behind the line, with a light trace towards the net.
            for clump in 0..<150 {
                let far = clump.isMultiple(of: 9), cx = luck.bell(0, 2), cy = Self.half.height + (far ? luck.bell(-2.4, 1.4) : luck.bell(0.3, 0.5)), ink = luck.next() < 0.4 ? straw : earth
                if !far { blob(cx, end * cy, 0.5, 0.34, ink, 0.34) }
                for _ in 0..<Int((far ? 0.05 : 0.17) / (wide * long)) {
                    let x = luck.bell(cx, 0.26), y = luck.bell(cy, 0.2), size = luck.next(0.6, 1.2)
                    c.setFillColor(ink.mix(.black, 0.18 * luck.next()).cg(far ? 0.4 : 0.6))
                    c.fillEllipse(in: CGRect(x: x - wide * size / 2, y: end * y - long * size / 2, width: wide * size, height: long * size))
                }
            }
        }
    }

    /// The nap follows the stripes. Its tile leaves the colour as it is where it is middle grey, and is finer on a small court.
    private func nap() {
        guard let tile = UIImage(named: "Background-grain-grass")?.cgImage else { return }
        let side = 192 * min(max(metre / 5, 0.6), 1.2) / metre
        c.saveGState()
        c.rotate(by: .pi / 2 - degrees * .pi / 180)
        c.setBlendMode(.overlay)
        c.setAlpha(0.46)
        c.draw(tile, in: CGRect(x: 0, y: 0, width: side, height: side), byTiling: true)
        c.restoreGState()
    }

    // MARK: The marks

    /// A soft patch.
    private func blob(_ x: Double, _ y: Double, _ width: Double, _ height: Double, _ ink: ArenaPaint.Ink, _ alpha: Double) {
        let colors = [1, 0.75, 0.3, 0].map { ink.cg(alpha * $0) } as CFArray
        guard let fade = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors, locations: [0, 0.35, 0.7, 1]) else { return }
        c.saveGState()
        c.translateBy(x: x, y: y)
        c.scaleBy(x: width, y: height)
        c.drawRadialGradient(fade, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1, options: [])
        c.restoreGState()
    }

    /// A broad band along the court, lost at both ends.
    private func pass(_ x: Double, _ half: Double, _ ink: ArenaPaint.Ink, _ alpha: Double) {
        guard let fade = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [0, 1, 1, 0].map { ink.cg(alpha * $0) } as CFArray, locations: [0, 0.2, 0.8, 1]) else { return }
        c.saveGState()
        c.clip(to: CGRect(x: x - half, y: -17, width: 2 * half, height: 34))
        c.drawLinearGradient(fade, start: CGPoint(x: 0, y: -17), end: CGPoint(x: 0, y: 17), options: [])
        c.restoreGState()
    }

    /// A thin curved line, along the baseline before it is turned.
    private func streak(_ long: Double, _ y: Double, _ bend: Double, _ wide: Double, _ ink: ArenaPaint.Ink, _ alpha: Double) {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: -long / 2, y: y))
        path.addQuadCurve(to: CGPoint(x: long / 2, y: y), control: CGPoint(x: 0, y: y + 2 * bend))
        c.setLineCap(.round)
        stroke(path, ink, alpha, wide)
    }

    private func turned(_ x: Double, _ y: Double, _ lean: Double, _ body: () -> Void) {
        c.saveGState()
        c.translateBy(x: x, y: y)
        c.rotate(by: lean)
        body()
        c.restoreGState()
    }

    private func stroke(_ path: CGPath, _ ink: ArenaPaint.Ink, _ alpha: Double, _ width: Double) {
        c.addPath(path)
        c.setLineWidth(width)
        c.setStrokeColor(ink.cg(alpha))
        c.strokePath()
    }
}

private nonisolated extension Random {
    mutating func next(_ from: Double, _ to: Double) -> Double { from + (to - from) * next() }
    /// Around a middle, seldom far from it.
    mutating func bell(_ middle: Double, _ spread: Double) -> Double { middle + (next() + next() + next() + next() - 2) * 1.73 * spread }
}

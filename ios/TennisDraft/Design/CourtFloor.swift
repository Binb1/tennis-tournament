import SwiftUI

/// What is behind every screen: the floor of the tournament's stadium, swept or mown by its keeper, and the corner of its
/// empty stands. Deep and calm, for white text everywhere. The one place to change the background of the app.
struct CourtFloor: View {
    /// Without them, the floor alone: a page whose court is printed at its top has its own wall.
    var stands = true
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        if contrast == .increased { theme.canvas(scheme) } else { Image(uiImage: image) }
    }

    /// Drawn once for each tournament, by day and by night, for the whole screen.
    private var image: UIImage {
        let key = "\(theme.id) \(scheme) \(stands)"
        if let image = Self.images[key] { return image }
        let screen = UIScreen.main, drawing = FloorDrawing(theme: theme, scheme: scheme)
        let renderer = ImageRenderer(content: Canvas { context, size in
            #if DEBUG
            if let floor = SoftFloor.current { return drawing.soft(floor, in: context, size, top: stands) }
            #endif
            if stands { drawing.stadium(in: context, size) } else { drawing.sweep(context, size) }
        }.frame(width: screen.bounds.width, height: screen.bounds.height))
        renderer.scale = screen.scale
        renderer.isOpaque = true
        let image = renderer.uiImage ?? UIImage()
        Self.images[key] = image
        return image
    }
    private static var images: [String: UIImage] = [:]
}

struct FloorDrawing {
    let id: Theme.ID
    let canvas, stands, accent: Color

    init(theme: Theme, scheme: ColorScheme) {
        id = theme.id
        // Everywhere the ground around the court has the canvas's hue, but New York's is green on navy: its seats are blue.
        let newYork = theme.id == .usopen
        canvas = theme.canvas(scheme)
        stands = newYork ? theme.court(scheme).mix(with: .black, by: 0.12, in: .device) : theme.surround(scheme)
        accent = newYork ? theme.surround(scheme) : theme.wall(scheme)
    }

    /// From the canvas (0) to the colour of the stands (1); below 0, towards black.
    func tone(_ by: Double) -> Color { canvas.mix(with: by < 0 ? .black : stands, by: abs(by), in: .device) }

    // MARK: The stands

    /// The tournament's own stands, seen from above, sweep round the top right corner of the screen.
    func stadium(in context: GraphicsContext, _ size: CGSize) {
        let bowl = Stadium.bowl(id), pit = bowl.outline(0), floor = pit.boundingRect, evenOdd = FillStyle(eoFill: true)
        var c = context
        c.fill(Path(CGRect(origin: .zero, size: size)), with: .color(canvas.mix(with: accent, by: 0.75, in: .device)))
        // The corner of the floor is always at the same place, and as big: a page's title is on the floor.
        let points = 580 / floor.width // in a unit of the bowl
        c.translateBy(x: size.width * 0.89, y: 6)
        c.rotate(by: .degrees(-14))
        c.scaleBy(x: points, y: points)
        c.translateBy(x: -floor.maxX, y: -floor.minY)

        let concrete = GraphicsContext.Shading.color(tone(0.62))
        c.stroke(Path { path in bowl.tiers.forEach { path.addPath($0.floor) } }, with: concrete, style: StrokeStyle(lineWidth: 2 * Bowl.rim, lineJoin: .round))
        for (index, tier) in bowl.tiers.enumerated().reversed() {
            let up = 0.12 * Double(index) / Double(max(1, bowl.tiers.count - 1))
            c.fill(tier.floor, with: concrete, style: evenOdd)
            var walkway = c
            walkway.clip(to: tier.floor, style: evenOdd)
            walkway.fill(tier.seats.offsetBy(dx: 5, dy: 7), with: .color(tone(0.3)), style: evenOdd)
            c.fill(tier.seats, with: .color(tone(0.12 + up)), style: evenOdd)
            var seats = c
            seats.clip(to: tier.seats, style: evenOdd)
            for row in tier.rows { seats.stroke(bowl.outline(row), with: .color(tone(0.28 + up)), style: StrokeStyle(lineWidth: 5.6, dash: [6, 1.6])) }
            c.stroke(tier.stairs, with: concrete, lineWidth: Bowl.stair)
            c.stroke(tier.stairs, with: .color(tone(0.36)), style: StrokeStyle(lineWidth: Bowl.stair, dash: [1.4, 3], dashPhase: -3))
        }
        for tier in bowl.tiers { c.stroke(tier.doors, with: .color(tone(-0.4)), lineWidth: 11) }
        c.fill(bowl.outline(Bowl.wall), with: .color(accent))
        // Late in the day: the shade of the stands reaches far over the floor. How it was swept only shows in the sun.
        c.fill(pit, with: .color(tone(-0.2)))
        c.clip(to: pit)
        c.clip(to: pit.offsetBy(dx: -86 / points, dy: 166 / points))
        c.concatenate(c.transform.inverted().concatenating(context.transform)) // back to the points of the screen
        sweep(c, size)
    }

    // MARK: The floor

    /// Lanes that bend the other way from the stands, or go straight at them: they are never taken for more stands.
    func sweep(_ context: GraphicsContext, _ size: CGSize) {
        switch id.surface {
        case .grass: mow(context, size)
        case .clay: sweep(context, size, clay: true)
        case .hard: sweep(context, size, clay: false)
        }
    }

    private var light: Color { tone(0.38) }
    private var dark: Color { tone(0.1) }

    /// Mown stripes, whose blades lean one way then the other.
    private func mow(_ context: GraphicsContext, _ size: CGSize) {
        var c = context, random = Random()
        c.translateBy(x: 0, y: size.height)
        c.rotate(by: .degrees(-56))
        for lane in -8..<12 {
            let y = Double(lane) * 62, up = lane.isMultiple(of: 2)
            c.fill(Path(CGRect(x: -500, y: y, width: 1900, height: 62)), with: .color(up ? light : dark))
            let blades = Path { path in
                for _ in 0..<900 {
                    let at = CGPoint(x: random.next() * 1900 - 500, y: y + 5 + random.next() * 52)
                    path.addLines([at, CGPoint(x: at.x + 7, y: at.y + (up ? 2 : -2))])
                }
            }
            c.stroke(blades, with: .color(up ? dark : light), lineWidth: 1.1)
        }
    }

    /// Lanes around two points: clay keeps the teeth of the drag net, a hard court the water the squeegee leaves on its edge.
    private func sweep(_ context: GraphicsContext, _ size: CGSize, clay: Bool) {
        for (x, y, radius) in [(size.width + 170, size.height + 110, 1302.0), (size.width * 0.2, size.height + 300, 496)] {
            func ring(_ r: Double) -> Path { Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)) }
            for (index, r) in stride(from: radius, to: 0, by: -62).enumerated() {
                let lit = index.isMultiple(of: 2)
                context.fill(ring(r), with: .color(lit ? light : dark))
                if clay {
                    for groove in stride(from: r - 4, to: max(0, r - 60), by: -6) { context.stroke(ring(groove), with: .color(tone(lit ? 0.24 : 0)), lineWidth: 1.6) }
                } else {
                    context.stroke(ring(r - 1.5), with: .color(tone(lit ? 0.52 : 0.24)), lineWidth: 2.5)
                }
            }
        }
    }
}

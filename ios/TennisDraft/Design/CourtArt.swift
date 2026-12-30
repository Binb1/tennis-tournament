import SwiftUI

/// Trial backgrounds, in Debug builds: `-bg n1` to `n6` instead of today's floor (`m0`), with `-grain 0`, `1` or `2`.
/// Soft washes of the court's own colours, matte, under a grain like that of printed paper. No line, no form.
/// `-cardGrain YES` puts the same matter on the cards.
enum CourtArt: String {
    /// The court's colour at full strength, as on a printed ticket.
    case ticket = "n1"
    /// The same with the lights lower: the cards stand out.
    case deep = "n2"
    /// The court's colour and that of its wall, melting into each other.
    case twoCourts = "n3"
    /// Nearly black, with a faint glow.
    case night = "n4"
    /// A wide warm sun at the top, the court resting below.
    case sun = "n5"
    /// The light is the same everywhere, only the colour turns, as on shot silk.
    case silk = "n6"
    /// The ground of a card.
    case card

    #if DEBUG
    private static let settings = UserDefaults.standard
    static let page = settings.string(forKey: "bg").flatMap(CourtArt.init)
    static let onCards = settings.bool(forKey: "cardGrain")
    /// The background alone, without the page.
    static let alone = settings.bool(forKey: "bgAlone")
    static let grain = settings.object(forKey: "grain") == nil ? 1 : settings.double(forKey: "grain")
    #else
    static let page: CourtArt? = nil, onCards = false, alone = false, grain = 1.0
    #endif

    /// What one point of the wash is: how light, from 0 to 1, how much of the court's colour, and how far its hue has turned,
    /// in radians. `x` and `y` go from 0 to 1.
    private func tone(_ x: Double, _ y: Double) -> (light: Double, chroma: Double, turn: Double) {
        func pool(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double) -> Double { exp(-pow((x - cx) / rx, 2) - pow((y - cy) / ry, 2)) }
        switch self {
        case .ticket, .deep:
            let light = min(0.12 + 0.22 * x + 0.85 * pool(0.95, 0.1, 0.55, 0.17) + 0.6 * pool(0.75, 0.72, 0.6, 0.2) - 0.1 * pool(0, 0.35, 0.5, 0.3), 1)
            return (light, 0.74 - 0.06 * light, 0.34 * light - 0.14)
        case .twoCourts:
            return (0.3 + 0.6 * pool(0.95, 0.06, 0.7, 0.24) + 0.45 * pool(0.1, 0.8, 0.7, 0.22), 0.82, 0)
        case .night:
            return (0.05 + 0.75 * pool(1, 0.06, 0.6, 0.17) + 0.45 * pool(0, 0.62, 0.5, 0.2), 0.5, 0.35 * pool(0, 0.62, 0.6, 0.3))
        case .sun:
            let sun = pool(0.7, 0.03, 0.72, 0.24)
            return (0.12 + 0.88 * sun, 0.85 - 0.1 * sun, sun)
        case .silk:
            return (0.5, 0.82, sin(2.2 * x + 4.4 * y - 0.6))
        case .card:
            let light = 0.15 + 0.2 * x + 0.65 * pool(0.95, 0.75, 0.5, 0.6)
            return (light, 0.8 - 0.1 * light, 0.34 * light - 0.14)
        }
    }

    /// The contrast of white words on the darkest and on the lightest of it.
    private var depth: (dark: Double, light: Double) {
        switch self {
        case .ticket: (10, 5.2)
        case .deep: (16, 8.2)
        case .twoCourts: (14, 5.4)
        case .night: (18.5, 11.5)
        case .sun: (15, 5.2)
        case .silk: (8, 8)
        case .card: (9, 5.4)
        }
    }

    /// How much of the grain it takes to be seen: the darker, the more.
    private var grain: Double {
        switch self {
        case .night: 1
        case .deep, .twoCourts, .sun: 0.6
        default: 0.46
        }
    }

    private static var known: [String: [Color]] = [:]

    private func colors(_ theme: Theme, _ scheme: ColorScheme, columns: Int, rows: Int) -> [Color] {
        let key = "\(self) \(theme.id) \(scheme)"
        if let known = Self.known[key] { return known }
        let court = Tint(theme.court(.light)), wall = Tint(theme.wall(.light)), night = scheme == .dark
        let colors = (0..<columns * rows).map { index in
            let x = Double(index % columns) / Double(columns - 1), y = Double(index / columns) / Double(rows - 1)
            var (light, chroma, turn) = tone(x, y)
            var tint = court
            // On clay the second glow is redder: towards yellow, a dark orange is mud too.
            if self == .night, court.degrees < 75 { turn = -turn }
            // In the shade, a green leans to blue: towards yellow it is mud.
            if [.ticket, .deep, .card].contains(self), (100..<180).contains(court.degrees) { turn = -turn }
            if self == .sun {
                // Towards the orange of a low sun, by the shorter way.
                turn *= max(-0.9, min(0.9, remainder(0.75 - court.hue, 2 * .pi)))
            }
            if self == .silk {
                // Half a turn of colour, on the side away from yellow.
                let hue = court.degrees
                turn = turn * 0.45 + (hue < 75 ? -0.35 : hue < 160 ? 0.5 : 0)
            }
            if self == .twoCourts {
                let other = 1 / (1 + exp(-5 * (0.9 * y - 0.6 * x - 0.12)))
                let way = remainder(wall.hue - court.hue, 2 * .pi)
                let strong = court.chroma + (max(wall.chroma, 0.1) - court.chroma) * other
                if court.degrees < 75, way > 0 {
                    // From clay to green, yellow would be in between: they meet in the dark, without colour.
                    light -= 0.6 * exp(-pow((other - 0.5) / 0.25, 2))
                    tint = Tint(chroma: strong * abs(1 - 2 * other), hue: other < 0.5 ? court.hue : wall.hue)
                } else {
                    tint = Tint(chroma: strong, hue: court.hue + way * other)
                }
            }
            let contrast = depth.dark * pow(depth.light / depth.dark, max(light, 0)) * (night ? 1.45 : 1)
            return Tint(chroma: tint.chroma * chroma, hue: tint.hue + turn).offYellow(from: court).color(contrast: min(contrast, 19.5))
        }
        Self.known[key] = colors
        return colors
    }

    func view(_ theme: Theme, _ scheme: ColorScheme) -> some View {
        let columns = 5, rows = self == .card ? 4 : 8
        return MeshGradient(
            width: columns, height: rows,
            points: (0..<columns * rows).map { [Float($0 % columns) / Float(columns - 1), Float($0 / columns) / Float(rows - 1)] },
            colors: colors(theme, scheme, columns: columns, rows: rows), colorSpace: .perceptual
        )
        .overlay { Self.tile.resizable(resizingMode: .tile).blendMode(.overlay).opacity([0, grain, min(grain * 1.8, 1)][min(max(Int(Self.grain), 0), 2)]) }
        .compositingGroup()
    }

    /// 128 points wide, at the pixel size of the screen.
    static var tile = Image(decorative: "Background-grain")
}

/// A hue and how strong it is (OKLCH), without its light: that is chosen by the contrast of white words on it.
struct Tint {
    var chroma, hue: Double

    init(chroma: Double, hue: Double) { (self.chroma, self.hue) = (chroma, hue) }

    init(_ color: Color) {
        let c = color.resolve(in: EnvironmentValues()), (r, g, b) = (Double(c.linearRed), Double(c.linearGreen), Double(c.linearBlue))
        let l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
        let m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
        let s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
        let x = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s, y = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
        (chroma, hue) = (hypot(x, y), atan2(y, x))
    }

    var degrees: Double { (hue * 180 / .pi + 360).truncatingRemainder(dividingBy: 360) }

    /// Yellow is for what is left to do, and its deep shades are mud: a warm court stops at orange, a green one at grass.
    func offYellow(from court: Tint) -> Tint {
        if court.degrees < 75, (58..<180).contains(degrees), self.hue - court.hue < 0.6 { return Tint(chroma: chroma, hue: 58 * .pi / 180) }
        if (100..<180).contains(court.degrees), (40..<136).contains(degrees) { return Tint(chroma: chroma, hue: 136 * .pi / 180) }
        return self
    }

    func color(contrast: Double) -> Color {
        var low = 0.0, high = 1.0, found = [0.0, 0, 0]
        for _ in 0..<16 {
            let light = (low + high) / 2
            // Less colour where a screen cannot show it.
            found = stride(from: 1, through: 0, by: -0.02).lazy.map { rgb(light, chroma * $0) }.first { $0.allSatisfy { $0 > -0.0005 && $0 < 1 } } ?? [light, light, light]
            if 1.05 / (0.2126 * found[0] + 0.7152 * found[1] + 0.0722 * found[2] + 0.05) > contrast { low = light } else { high = light }
        }
        return Color(.sRGBLinear, red: max(found[0], 0), green: max(found[1], 0), blue: max(found[2], 0))
    }

    private func rgb(_ light: Double, _ chroma: Double) -> [Double] {
        let a = chroma * cos(hue), b = chroma * sin(hue)
        let l = pow(light + 0.3963377774 * a + 0.2158037573 * b, 3)
        let m = pow(light - 0.1055613458 * a - 0.0638541728 * b, 3)
        let s = pow(light - 0.0894841775 * a - 1.2914855480 * b, 3)
        return [4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s, -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s, -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s]
    }
}

import SwiftUI

/// Trial backgrounds, in Debug builds: `-bg n1`, `n12` or `n2` instead of today's floor. Soft washes of the court's own
/// colours, matte, under the grain of its surface. No line, no form. The cards are of the same matter.
/// `-grain 0`, `1` or `2`; `-surfaceGrain NO` for the grain of the hard courts everywhere; `-cardGrain NO` for plain cards.
enum CourtArt: String {
    /// The court's colour at full strength, as on a printed ticket.
    case ticket = "n1"
    /// Between the two: the lights of the first, the cards standing out as on the second.
    case mix = "n12"
    /// The first with the lights lower.
    case deep = "n2"
    /// The ground of a card, and that of a very high one: it repeats downwards.
    case card, column

    #if DEBUG || TRIAL
    private static let settings = UserDefaults.standard
    private static func flag(_ name: String) -> Bool { settings.object(forKey: name) == nil || settings.bool(forKey: name) }
    static let page = settings.string(forKey: "bg").flatMap(CourtArt.init)
    static let onCards = page != nil && flag("cardGrain")
    /// The background alone, without the page.
    static let alone = settings.bool(forKey: "bgAlone")
    private static let level = settings.object(forKey: "grain") == nil ? 1 : settings.integer(forKey: "grain")
    private static let bySurface = flag("surfaceGrain")
    #else
    static let page: CourtArt? = nil, onCards = false, alone = false
    private static let level = 1, bySurface = true
    #endif

    // MARK: The wash

    /// What one point of the wash is: how light, from 0 to 1, how much of the court's colour, and how far its hue has turned,
    /// in radians. `x` and `y` go from 0 to 1.
    private func tone(_ x: Double, _ y: Double) -> (light: Double, chroma: Double, turn: Double) {
        func pool(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double) -> Double { exp(-pow((x - cx) / rx, 2) - pow((y - cy) / ry, 2)) }
        switch self {
        case .ticket, .deep:
            let light = min(0.12 + 0.22 * x + 0.85 * pool(0.95, 0.1, 0.55, 0.17) + 0.6 * pool(0.75, 0.72, 0.6, 0.2) - 0.1 * pool(0, 0.35, 0.5, 0.3), 1)
            return (light, 0.74 - 0.06 * light, 0.34 * light - 0.14)
        case .mix:
            // The two pools are lighter and wider than on the second, and the page rests between them, behind the cards.
            let light = min(0.1 + 0.16 * x + 0.9 * pool(0.95, 0.08, 0.62, 0.17) + 0.62 * pool(0.8, 0.86, 0.65, 0.17), 1)
            return (light, 0.72 - 0.05 * light, 0.24 * light - 0.11)
        case .card, .column:
            let light = 0.15 + 0.2 * x + (self == .card ? 0.65 * pool(0.95, 0.75, 0.5, 0.6) : 0)
            return (light, 0.8 - 0.1 * light, 0.34 * light - 0.14)
        }
    }

    /// The contrast of white words on the darkest and on the lightest of it.
    private func depth(_ surface: Theme.ID.Surface) -> (dark: Double, light: Double) {
        switch self {
        case .ticket: (10, 5.2)
        // A deep red is brown: clay stays lighter. Its cards are told by their edge and their shadow.
        case .mix: surface == .clay ? (11.8, 6.6) : (13.5, 6.6)
        case .deep: (16, 8.2)
        case .card, .column: (9.2, 6.5)
        }
    }

    private func colors(_ theme: Theme, _ scheme: ColorScheme, columns: Int, rows: Int) -> [Color] {
        let court = Tint(theme.court(.light)), depth = depth(theme.id.surface)
        return (0..<columns * rows).map { index in
            let tone = tone(Double(index % columns) / Double(columns - 1), Double(index / columns) / Double(rows - 1))
            // In the shade, a green leans to blue: towards yellow it is mud.
            let turn = (100..<180).contains(court.degrees) ? -tone.turn : tone.turn
            let contrast = depth.dark * pow(depth.light / depth.dark, max(tone.light, 0)) * (scheme == .dark ? 1.45 : 1)
            return Tint(chroma: court.chroma * tone.chroma, hue: court.hue + turn).offYellow(from: court).color(contrast: min(contrast, 19.5))
        }
    }

    // MARK: The grain

    /// The three tiles look as strong as each other; a dark wash takes more to show it.
    private var grain: Double {
        let base = switch self {
        case .deep: 0.6
        case .mix: 0.52
        default: 0.46
        }
        return [0, base, min(base * 1.8, 1)][min(max(Self.level, 0), 2)]
    }

    private static func tile(_ surface: Theme.ID.Surface) -> Image {
        switch bySurface ? surface : .hard {
        case .hard: Image(decorative: "Background-grain")
        case .clay: Image(decorative: "Background-grain-clay")
        case .grass: Image(decorative: "Background-grain-grass")
        }
    }

    // MARK: The picture

    func view(_ theme: Theme, _ scheme: ColorScheme) -> some View {
        let columns = 5, rows = self == .card || self == .column ? 4 : 8
        return MeshGradient(
            width: columns, height: rows,
            points: (0..<columns * rows).map { [Float($0 % columns) / Float(columns - 1), Float($0 / columns) / Float(rows - 1)] },
            colors: colors(theme, scheme, columns: columns, rows: rows), colorSpace: .perceptual
        )
        .overlay { Self.tile(theme.id.surface).resizable(resizingMode: .tile).blendMode(.overlay).opacity(grain) }
        .compositingGroup()
    }

    /// The pictures of the cards, 48 MB at most. The system empties it when memory is short.
    private static let pictures = { let cache = NSCache<NSString, UIImage>(); cache.totalCostLimit = 48 << 20; return cache }()

    /// Drawn once for a court, a size, and day or night.
    func picture(_ theme: Theme, _ scheme: ColorScheme, _ size: CGSize) -> UIImage {
        let key = "\(self) \(theme.id) \(scheme) \(size)" as NSString
        if let picture = Self.pictures.object(forKey: key) { return picture }
        let renderer = ImageRenderer(content: view(theme, scheme).frame(width: size.width, height: size.height))
        renderer.scale = UIScreen.main.scale
        renderer.isOpaque = true
        let picture = renderer.uiImage ?? UIImage()
        Self.pictures.setObject(picture, forKey: key, cost: picture.cgImage.map { $0.bytesPerRow * $0.height } ?? 0)
        return picture
    }
}

/// The wash of a card. Cards of about the same height share a picture, a little higher than they are.
struct CardArt: View {
    let theme: Theme
    let scheme: ColorScheme
    private static let heights: [CGFloat] = [64, 96, 136, 192, 272, 384, 544, 768]

    var body: some View {
        GeometryReader { card in
            let width = card.size.width.rounded(.up)
            if width > 0 {
                if let height = Self.heights.first(where: { $0 >= card.size.height }) {
                    Image(uiImage: CourtArt.card.picture(theme, scheme, CGSize(width: width, height: height)))
                } else {
                    // A long ranking: 384 points hold a whole number of tiles of each grain.
                    Image(uiImage: CourtArt.column.picture(theme, scheme, CGSize(width: width, height: 384))).resizable(resizingMode: .tile)
                }
            }
        }
    }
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

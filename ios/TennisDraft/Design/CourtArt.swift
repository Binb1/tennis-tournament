import SwiftUI

/// The matter of the app: soft washes of the court's own colours, matte. No line, no form. The page is under the grain of its
/// surface; the cards have none.
enum CourtArt {
    case page, card

    // MARK: The wash

    /// What one point of the wash is: how light, from 0 to 1, how much of the court's colour, and how far its hue has turned,
    /// in radians. `x` and `y` go from 0 to 1.
    private func tone(_ x: Double, _ y: Double) -> (light: Double, chroma: Double, turn: Double) {
        func pool(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double) -> Double { exp(-pow((x - cx) / rx, 2) - pow((y - cy) / ry, 2)) }
        switch self {
        case .page:
            // Two pools of light, and rest between them, behind the cards.
            let light = min(0.1 + 0.16 * x + 0.9 * pool(0.95, 0.08, 0.62, 0.17) + 0.62 * pool(0.8, 0.86, 0.65, 0.17), 1)
            return (light, 0.72 - 0.05 * light, 0.24 * light - 0.11)
        case .card:
            let light = 0.15 + 0.2 * x + 0.65 * pool(0.95, 0.75, 0.5, 0.6)
            return (light, 0.8 - 0.1 * light, 0.34 * light - 0.14)
        }
    }

    /// The contrast of white words on the darkest and on the lightest of it.
    private func depth(_ surface: Theme.ID.Surface) -> (dark: Double, light: Double) {
        switch self {
        // A deep red is brown: clay stays lighter. The cards are told by their edge and their shadow.
        case .page: surface == .clay ? (11.8, 6.6) : (13.5, 6.6)
        case .card: (9.2, 6.5)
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

    private func wash(_ theme: Theme, _ scheme: ColorScheme) -> MeshGradient {
        let columns = 5, rows = self == .card ? 4 : 8
        return MeshGradient(
            width: columns, height: rows,
            points: (0..<columns * rows).map { [Float($0 % columns) / Float(columns - 1), Float($0 / columns) / Float(rows - 1)] },
            colors: colors(theme, scheme, columns: columns, rows: rows), colorSpace: .perceptual
        )
    }

    // MARK: The pictures

    /// The page, under its grain. The three tiles look as strong as each other.
    static func floor(_ theme: Theme, _ scheme: ColorScheme) -> some View {
        let tile = switch theme.id.surface {
        case .hard: Image(decorative: "Background-grain")
        case .clay: Image(decorative: "Background-grain-clay")
        case .grass: Image(decorative: "Background-grain-grass")
        }
        return page.wash(theme, scheme)
            .overlay { tile.resizable(resizingMode: .tile).blendMode(.overlay).opacity(0.34) }
            .compositingGroup()
    }

    /// The wash of a card, drawn once for a court, by day and by night, then stretched over every card: it has no detail.
    static func card(_ theme: Theme, _ scheme: ColorScheme) -> UIImage {
        let key = "\(theme.id) \(scheme)" as NSString
        if let card = cards.object(forKey: key) { return card }
        let renderer = ImageRenderer(content: card.wash(theme, scheme).frame(width: 180, height: 90))
        renderer.scale = 2
        renderer.isOpaque = true
        guard let card = renderer.uiImage else { return UIImage() }
        cards.setObject(card, forKey: key)
        return card
    }
    private static let cards = NSCache<NSString, UIImage>()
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

import SwiftUI

/// What is behind every screen: the floor of the tournament's stadium, the curve of its wall round the top right corner, and
/// one wide lane swept on it. Flat, deep and calm, for white text everywhere and for cards full of detail. The one place to
/// change the background of the app.
struct CourtFloor: View {
    /// Without it, the floor alone: a page with its court or its stadium at the top has its own wall.
    var wall = true
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        if contrast == .increased { theme.canvas(scheme) } else { Image(uiImage: image) }
    }

    /// Drawn once for each tournament, by day and by night, for the whole screen. The last few are kept.
    private var image: UIImage {
        let key = "\(theme.id) \(scheme) \(wall)" as NSString
        if let image = Self.images.object(forKey: key) { return image }
        if let image = CourtArt.image(theme, scheme) {
            Self.images.setObject(image, forKey: key)
            return image
        }
        let screen = UIScreen.main
        let renderer = ImageRenderer(content: Canvas { draw(in: $0, $1) }.frame(width: screen.bounds.width, height: screen.bounds.height))
        renderer.scale = screen.scale
        renderer.isOpaque = true
        let image = renderer.uiImage ?? UIImage()
        Self.images.setObject(image, forKey: key)
        return image
    }
    private static let images = { let images = NSCache<NSString, UIImage>(); images.countLimit = 6; return images }()

    private func draw(in context: GraphicsContext, _ size: CGSize) {
        // Everywhere the ground around the court has the canvas's hue, but New York's is green on navy: its stands are blue.
        let newYork = theme.id == .usopen, canvas = theme.canvas(scheme)
        let stands = newYork ? theme.court(scheme).mix(with: .black, by: 0.12, in: .device) : theme.surround(scheme)
        let accent = newYork ? theme.surround(scheme) : theme.wall(scheme)
        /// From the canvas (0) to the colour of the stands (1).
        func tone(_ by: Double) -> GraphicsContext.Shading { .color(canvas.mix(with: stands, by: by, in: .device)) }

        var floor = context
        context.fill(Path(CGRect(origin: .zero, size: size)), with: tone(wall ? 0.3 : 0.06))
        if wall {
            // The corner of the floor is always at the same place, and as big: a page's title is on the floor.
            let bowl = Stadium.bowl(theme.id), box = bowl.outline(0).boundingRect, points = 580 / box.width
            floor.translateBy(x: size.width * 0.89, y: 6)
            floor.rotate(by: .degrees(-14))
            floor.scaleBy(x: points, y: points)
            floor.translateBy(x: -box.maxX, y: -box.minY)
            floor.fill(bowl.outline(13), with: .color(accent.mix(with: canvas, by: 0.12, in: .device)))
            floor.fill(bowl.outline(0), with: tone(0.06))
            floor.clip(to: bowl.outline(0))
            floor.concatenate(floor.transform.inverted().concatenating(context.transform)) // back to the points of the screen
        }
        floor.fill(Path(ellipseIn: CGRect(x: size.width * 0.2 - 700, y: size.height - 440, width: 1400, height: 1400)), with: tone(0.22))
    }
}

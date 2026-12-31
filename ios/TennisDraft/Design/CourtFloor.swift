import SwiftUI

/// What is behind every screen: the colours of the tournament's court, washed and matte (`CourtArt`). Deep and calm, for white
/// text everywhere and for cards full of detail. The one place to change the background of the app.
struct CourtFloor: View {
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        if contrast == .increased { theme.canvas(scheme) } else { Image(uiImage: image) }
    }

    /// Drawn once for each tournament, by day and by night, for the whole screen. The last few are kept.
    private var image: UIImage {
        let key = "\(theme.id) \(scheme)" as NSString
        if let image = Self.images.object(forKey: key) { return image }
        let screen = UIScreen.main
        let renderer = ImageRenderer(content: CourtArt.floor(theme, scheme).frame(width: screen.bounds.width, height: screen.bounds.height))
        renderer.scale = screen.scale
        renderer.isOpaque = true
        guard let image = renderer.uiImage else { return UIImage() }
        Self.images.setObject(image, forKey: key)
        return image
    }
    private static let images = { let images = NSCache<NSString, UIImage>(); images.countLimit = 6; return images }()
}

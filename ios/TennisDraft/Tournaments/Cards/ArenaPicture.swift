import Accelerate
import ImageIO
import SwiftUI
import UIKit

/// A picture of an arena, made from its files once on another thread, then only moved. Cards ask for what they show and no more.
nonisolated struct ArenaPicture: Hashable {
    enum Layer { case stadium, standing }

    let arena: Arena
    var layer = Layer.stadium
    /// The size: the width of a photo, or a metre of a flat one; and the turn of a flat one.
    let points, degrees: Double
    /// The part to show, from the centre of the stadium.
    let part: CGRect
    /// The pixels of a point on this screen.
    let scale: Double

    var pixels: (width: Int, height: Int) { (Int((part.width * scale).rounded()), Int((part.height * scale).rounded())) }
}

/// The finished pictures, 96 MB at most. The system empties it when memory is short.
@MainActor enum ArenaPictures {
    private static let cache = { let cache = NSCache<NSString, UIImage>(); cache.totalCostLimit = 96 << 20; return cache }()
    private static let press = ArenaPress()

    static func ready(_ picture: ArenaPicture) -> UIImage? { cache.object(forKey: key(picture)) }

    @discardableResult static func image(_ picture: ArenaPicture) async -> UIImage {
        if let image = ready(picture) { return image }
        let image = await press.make(picture)
        cache.setObject(image, forKey: key(picture), cost: Int(image.size.width * image.size.height * image.scale * image.scale * 4))
        return image
    }

    /// For `StandingCrowd`: not kept, it is large.
    static func crowd(_ picture: ArenaPicture) async -> UIImage? { await press.crowd(picture) }

    private static func key(_ picture: ArenaPicture) -> NSString { "\(picture.hashValue)" as NSString }
}

/// On the card, of all that is drawn next. The sun is at the top left.
private nonisolated func shadow(_ points: Double, in c: CGContext) {
    c.setShadow(offset: CGSize(width: 5 * points + 1, height: 16 * points + 1.5), blur: 20 * points + 2, color: CGColor(gray: 0, alpha: 0.5))
}

private actor ArenaPress {
    /// Reduced once, to the very pixels it is shown on.
    func make(_ picture: ArenaPicture) -> UIImage {
        if let photo = picture.arena.photo { return self.photo(picture, photo) }
        guard let flat = picture.arena.flat,
              let small = file("\(flat.key)-\(picture.degrees == ArenaFlat.row ? "row" : "large")")?.reduced(width: picture.pixels.width, height: picture.pixels.height) else { return UIImage() }
        return UIImage(cgImage: small, scale: picture.scale, orientation: .up)
    }

    /// With a shadow.
    private func photo(_ picture: ArenaPicture, _ photo: ArenaPhoto) -> UIImage {
        // In pixels, around the centre of the stadium.
        let unit = picture.points * picture.scale, box = photo.picture
        let x = (-picture.part.minX * picture.scale + (box.minX - 0.5) * unit).rounded(), y = (-picture.part.minY * picture.scale + (box.minY - photo.height / 2) * unit).rounded()
        guard let small = file("\(picture.arena.court.rawValue)-\(picture.layer == .standing ? "wave" : "live")")?.reduced(width: Int((box.width * unit).rounded()), height: Int((box.height * unit).rounded())) else { return UIImage() }
        let format = UIGraphicsImageRendererFormat()
        format.scale = picture.scale
        format.opaque = false
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: picture.part.size, format: format).image { context in
            if picture.layer != .standing { shadow(picture.points / 640, in: context.cgContext) }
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

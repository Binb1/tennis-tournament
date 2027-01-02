import Accelerate
import ImageIO
import SwiftUI
import UIKit

/// A picture of an arena, made from its files once on another thread, then only moved. Cards ask for what they show and no more.
nonisolated struct ArenaPicture: Hashable {
    let arena: Arena
    /// Under its floodlights. A flat one is the same by day.
    let night: Bool
    /// The size: the width of a photo, or a metre of a flat one; and the turn of a flat one.
    let points, degrees: Double
    /// Where it goes, from the centre of the stadium: in whole pixels.
    let part: CGRect
    /// The pixels of a point on this screen.
    let scale: Double

    var pixels: (width: Int, height: Int) { (Int((part.width * scale).rounded()), Int((part.height * scale).rounded())) }

    /// Everyone sitting, everyone standing, and who sits where: the same frame for the three.
    var files: (sitting: String, standing: String, map: String) {
        if let flat = arena.flat { return ("\(flat.key)-\(degrees == ArenaFlat.row ? "row" : "large")", "\(flat.key)-up", "\(flat.key)-map") }
        let look = "\(arena.court.rawValue)-\(night ? "live" : "day")"
        return (look, "\(look)-up", "\(arena.court.rawValue)-map")
    }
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

private actor ArenaPress {
    /// Reduced once, to the very pixels it is shown on.
    func make(_ picture: ArenaPicture) -> UIImage {
        guard let small = ArenaFiles.image(picture.files.sitting)?.reduced(width: picture.pixels.width, height: picture.pixels.height) else { return UIImage() }
        return UIImage(cgImage: small, scale: picture.scale, orientation: .up)
    }

    func crowd(_ picture: ArenaPicture) -> UIImage? {
        let (width, height) = picture.pixels, files = picture.files
        guard let up = ArenaFiles.image(files.standing)?.reduced(width: width, height: height), let map = ArenaFiles.image(files.map) else { return nil }
        return ArenaFiles.crowd(standing: up, map: map).map { UIImage(cgImage: $0, scale: picture.scale, orientation: .up) }
    }
}

nonisolated enum ArenaFiles {
    static func image(_ name: String) -> CGImage? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "webp"), let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    /// Everyone standing and, under it, who is at each pixel: in one image, a shader takes only one. The numbers of the map are never mixed.
    static func crowd(standing: CGImage, map: CGImage) -> CGImage? {
        let (width, height) = (standing.width, standing.height)
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let c = CGContext(data: nil, width: width, height: 2 * height, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        c.interpolationQuality = .none
        c.draw(standing, in: CGRect(x: 0, y: height, width: width, height: height))
        c.draw(map, in: CGRect(x: 0, y: 0, width: width, height: height))
        return c.makeImage()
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

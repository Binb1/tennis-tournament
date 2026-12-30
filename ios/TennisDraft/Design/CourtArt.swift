import SwiftUI

/// Trial backgrounds, in Debug builds: `-bg m1` to `m6` instead of today's floor (`m0`), with `-grain 0`, `1` or `2`.
/// Each is one grey picture of light (`ios/scripts/backgrounds.py`), read in the colours of the court.
enum CourtArt {
    #if DEBUG
    private static let name = UserDefaults.standard.string(forKey: "bg").flatMap { $0 == "m0" ? nil : $0 }
    /// How much of the grain is laid on the light: none, fine, stronger.
    private static let grain = [0, 0.3, 0.6][min(max(UserDefaults.standard.object(forKey: "grain") == nil ? 1 : UserDefaults.standard.integer(forKey: "grain"), 0), 2)]
    /// The background alone, without the page.
    static let alone = UserDefaults.standard.bool(forKey: "bgAlone")
    #else
    private static let name: String? = nil, grain = 0.3
    static let alone = false
    #endif
    static let isOn = name != nil

    /// The background for the whole screen, drawn once. The page's right corner is the picture's.
    static func image(_ theme: Theme, _ scheme: ColorScheme) -> UIImage? {
        guard let name, let map = UIImage(named: "Background-\(name)")?.cgImage, let tile = UIImage(named: "Background-grain")?.cgImage,
              let gray = CGColorSpace(name: CGColorSpace.genericGrayGamma2_2) else { return nil }
        let screen = UIScreen.main, scale = screen.scale
        let width = Int(screen.bounds.width * scale), height = Int(screen.bounds.height * scale)
        guard let light = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width, space: gray, bitmapInfo: 0) else { return nil }
        let grow = max(CGFloat(width) / CGFloat(map.width), CGFloat(height) / CGFloat(map.height))
        let size = CGSize(width: CGFloat(map.width) * grow, height: CGFloat(map.height) * grow)
        light.interpolationQuality = .high
        light.draw(map, in: CGRect(origin: CGPoint(x: CGFloat(width) - size.width, y: CGFloat(height) - size.height), size: size))
        light.setBlendMode(.overlay)
        light.setAlpha(grain)
        light.draw(tile, in: CGRect(x: 0, y: 0, width: tile.width, height: tile.height), byTiling: true)

        // The same bytes again, each one now the number of a colour.
        let colors = palette(theme, scheme)
        guard let bytes = light.makeImage()?.dataProvider,
              let space = CGColorSpace(indexedBaseSpace: CGColorSpace(name: CGColorSpace.sRGB)!, last: 255, colorTable: colors),
              let tinted = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: width, space: space,
                                   bitmapInfo: [], provider: bytes, decode: nil, shouldInterpolate: false, intent: .defaultIntent) else { return nil }
        let format = UIGraphicsImageRendererFormat()
        (format.scale, format.opaque) = (scale, true)
        return UIGraphicsImageRenderer(size: screen.bounds.size, format: format).image { _ in UIImage(cgImage: tinted).draw(in: screen.bounds) }
    }

    /// 256 colours from the dark to the glint. They are chosen by the contrast of white words on them, so a level of the
    /// picture says how readable it is, on every court: 7:1 up to 0.68, 4.5:1 up to 0.88.
    private static func palette(_ theme: Theme, _ scheme: ColorScheme) -> [UInt8] {
        let court = theme.court(scheme), canvas = theme.canvas(scheme), night = scheme == .dark ? 1.7 : 1
        // New York's ground is green: its light stays blue.
        let ground = theme.id == .usopen ? court.mix(with: .black, by: 0.25, in: .device) : theme.surround(scheme)
        let stops: [(at: Double, color: Color.Resolved)] = [
            (0, resolved(canvas.mix(with: .black, by: 0.7, in: .device))),
            (0.3, resolved(canvas.mix(with: .black, by: 0.05, in: .device))),
            (0.68, shade(ground.mix(with: court, by: 0.5, in: .device), contrast: 7.2 * night)),
            (0.88, shade(court, contrast: 4.65 * night)),
            (1, shade(court.mix(with: .white, by: 0.3, in: .device), contrast: 2.7 * night)),
        ]
        return (0..<256).flatMap { level -> [UInt8] in
            let at = Double(level) / 255, next = stops.firstIndex { $0.at >= at && $0.at > 0 }!
            let (a, b) = (stops[next - 1], stops[next]), t = Float((at - a.at) / (b.at - a.at))
            return [(a.color.red, b.color.red), (a.color.green, b.color.green), (a.color.blue, b.color.blue)].map { UInt8(min(max($0 + ($1 - $0) * t, 0), 1) * 255 + 0.5) }
        }
    }

    private static func resolved(_ color: Color) -> Color.Resolved { color.resolve(in: EnvironmentValues()) }

    /// The colour, darker or lighter until white has that contrast on it.
    private static func shade(_ color: Color, contrast target: Double) -> Color.Resolved {
        func contrast(_ c: Color.Resolved) -> Double {
            1.05 / (0.2126 * Double(c.linearRed) + 0.7152 * Double(c.linearGreen) + 0.0722 * Double(c.linearBlue) + 0.05)
        }
        let darker = contrast(resolved(color)) < target
        let shades = stride(from: 0, through: 1, by: 0.005).lazy.map { resolved(color.mix(with: darker ? .black : .white, by: $0, in: .device)) }
        return shades.first { darker ? contrast($0) >= target : contrast($0) <= target } ?? resolved(color)
    }
}

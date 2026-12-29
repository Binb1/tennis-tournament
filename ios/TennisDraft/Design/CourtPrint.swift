import SwiftUI

/// A tournament's court seen from above, big and at an angle, in flat colours: the print of its card and of its page.
struct CourtPrint: View {
    enum Crop {
        /// A corner of the court on the right, the text beside it.
        case card
        /// The end of the court at the top of a page; its wall closes it, and the page's canvas starts behind.
        case page
        /// A small square in a row.
        case thumbnail
    }

    let crop: Crop
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Canvas { context, size in
            var court = context
            // The origin is the middle of the baseline, one unit is a metre.
            switch crop {
            case .card: court.place(corner: CGPoint(x: size.width - 130, y: size.height * 0.56), degrees: 36, scale: 38)
            case .page: court.place(corner: CGPoint(x: 12, y: 196), degrees: -17, scale: 42)
            case .thumbnail: court.place(corner: CGPoint(x: size.width * 0.3, y: size.height * 0.72), degrees: 30, scale: 5)
            }
            let back = crop == .page ? 4.6 : 6 // metres behind the baseline
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(theme.canvas(scheme)))
            court.fill(Self.ground(beside: 5, behind: back + 0.9), with: .color(theme.wall(scheme)))
            court.fill(Self.ground(beside: 4, behind: back), with: .color(theme.surround(scheme)))
            court.fill(Self.ground(beside: 0, behind: 0), with: .color(theme.court(scheme)))
            // Large text takes the whole card: it does not run over white lines.
            if !typeSize.isAccessibilitySize || crop == .thumbnail {
                court.stroke(Self.lines, with: .color(.white.opacity(scheme == .dark ? 0.8 : 0.95)), lineWidth: crop == .thumbnail ? 0.3 : 0.1)
            }
        }
        .accessibilityHidden(true)
    }

    private static let width = 10.97, length = 23.77, alley = 1.37, service = 5.48

    /// The court, with that much ground around it.
    private static func ground(beside: Double, behind: Double) -> Path {
        Path(CGRect(x: -width / 2 - beside, y: -length - behind, width: width + 2 * beside, height: length + 2 * behind))
    }

    private static let lines = Path { path in
        let side = width / 2 - alley
        func line(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) { path.addLines([CGPoint(x: x1, y: y1), CGPoint(x: x2, y: y2)]) }
        path.addRect(CGRect(x: -width / 2, y: -length, width: width, height: length))
        for x in [-side, side] { line(x, 0, x, -length) }
        for y in [-service, service - length] { line(-side, y, side, y) }
        line(0, -service, 0, service - length)
        line(0, 0, 0, -0.45)
    }
}

private extension GraphicsContext {
    /// Draws in metres from here on, with the court's bottom left corner at that point.
    mutating func place(corner: CGPoint, degrees: Double, scale: Double) {
        translateBy(x: corner.x, y: corner.y)
        rotate(by: .degrees(degrees))
        scaleBy(x: scale, y: scale)
        translateBy(x: 10.97 / 2, y: 0)
    }
}

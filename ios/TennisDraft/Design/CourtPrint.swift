import SwiftUI

/// A tournament's court seen from above, big and at an angle, in flat colours: the print of a league's card and of a page.
struct CourtPrint: View {
    enum Crop {
        /// A corner of the court on the right, the text beside it on one plain colour.
        case card
        /// The end of the court at the top of a page: the court behind the bar, which is `bar` high, then plain ground for the
        /// header. The wall starts at `wall` on the right edge of the screen and goes down to the left; behind it, nothing.
        case page(bar: CGFloat, wall: CGFloat)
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
            var back = 12.0, scale = 5.0 // metres to the wall: out of a card
            switch crop {
            case .card:
                scale = 38
                court.place(x: -Self.width / 2, y: 0, at: CGPoint(x: size.width - 130, y: size.height * 0.56), degrees: 30, scale: scale)
            case .page(let bar, let wall):
                let tilt = Angle.degrees(14).radians
                scale = 42
                back = Double(wall - bar + 82) * cos(tilt) / scale
                court.place(x: 4.3 - back * tan(tilt), y: back, at: CGPoint(x: size.width, y: wall), degrees: -14, scale: scale)
            case .thumbnail:
                court.place(x: -Self.width / 2, y: 0, at: CGPoint(x: size.width * 0.3, y: size.height * 0.72), degrees: 30, scale: scale)
            }
            court.fill(Self.ground(beside: 13, behind: back + 0.9), with: .color(theme.wall(scheme)))
            court.fill(Self.ground(beside: 12, behind: back), with: .color(theme.surround(scheme)))
            court.fill(Self.ground(beside: 0, behind: 0), with: .color(theme.court(scheme)))
            // Large text takes the whole card: it does not run over white lines.
            if case .thumbnail = crop {} else if typeSize.isAccessibilitySize { return }
            let white = GraphicsContext.Shading.color(.white.opacity(scheme == .dark ? 0.8 : 0.95))
            court.stroke(Self.lines, with: white, lineWidth: (scale > 5 ? 4 : 1.5) / scale)
            // The net, and its shadow.
            let net = CGRect(x: -Self.width / 2 - 0.9, y: -Self.length / 2, width: Self.width + 1.8, height: 0.13)
            court.fill(Path(net.insetBy(dx: 0, dy: -0.3).offsetBy(dx: 0, dy: 0.36)), with: .color(.black.opacity(0.22)))
            court.fill(Path(net), with: white)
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
    /// Draws in metres from here on, with that point of the court at that point of the picture.
    mutating func place(x: Double, y: Double, at point: CGPoint, degrees: Double, scale: Double) {
        translateBy(x: point.x, y: point.y)
        rotate(by: .degrees(degrees))
        scaleBy(x: scale, y: scale)
        translateBy(x: -x, y: -y)
    }
}

import SwiftUI

/// A tournament's court seen from above, big and at an angle, in flat colours: the print of its card and of its page.
struct CourtPrint: View {
    enum Crop {
        /// A piece of the court on the right, the text beside it on one plain colour. The number, any number, chooses the piece and its tilt.
        case card(Int)
        /// The end of the court at the top of a page: the court behind the bar, which is `bar` high, then plain ground for the
        /// header. The wall starts at `wall` on the right edge of the screen and goes down to the left; behind it, the canvas.
        case page(bar: CGFloat, wall: CGFloat)
        /// A small square in a row.
        case thumbnail
    }

    let crop: Crop
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize

    /// A point of the court, in metres from the middle of the baseline, and where a card shows it: from its right edge, and
    /// down its height.
    private static let pieces: [(x: Double, y: Double, right: Double, down: Double, degrees: Double, scale: Double)] = [
        (-width / 2, 0, 130, 0.56, 36, 38), // a corner
        (0, -service, 96, 0.5, 102, 58), // the T
        (-width / 2, -length / 2, 112, 0.62, 14, 44), // the net, from the side
        (0, 0, 118, 0.5, 68, 44), // the middle of the baseline
        (-width / 2, -length, 112, 0.4, -30, 38), // the other corner
        (0, -service, 100, 0.55, 74, 58),
        (-width / 2, -service, 120, 0.55, -16, 46), // the alley and the service line
    ]

    var body: some View {
        Canvas { context, size in
            var court = context
            // The origin is the middle of the baseline, one unit is a metre.
            var back = 12.0, scale = 5.0 // metres to the wall: out of a card
            switch crop {
            case .card(let number):
                let piece = Self.pieces[number % Self.pieces.count]
                scale = piece.scale
                court.place(x: piece.x, y: piece.y, at: CGPoint(x: size.width - piece.right, y: size.height * piece.down), degrees: piece.degrees + Double(number / 7 % 5 - 2) * 3, scale: scale)
            case .page(let bar, let wall):
                let tilt = Angle.degrees(14).radians
                scale = 42
                back = Double(wall - bar + 82) * cos(tilt) / scale
                court.place(x: 4.3 - back * tan(tilt), y: back, at: CGPoint(x: size.width, y: wall), degrees: -14, scale: scale)
            case .thumbnail:
                court.place(x: -Self.width / 2, y: 0, at: CGPoint(x: size.width * 0.3, y: size.height * 0.72), degrees: 30, scale: scale)
            }
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(theme.canvas(scheme)))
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

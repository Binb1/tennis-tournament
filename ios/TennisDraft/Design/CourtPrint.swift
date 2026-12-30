import SwiftUI

/// A tournament's court seen from above, at an angle, in flat colours: a small square in a row.
struct CourtPrint: View {
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme

    var body: some View {
        Canvas { context, size in
            // The origin is the middle of the baseline, one unit is a metre. The wall is out of sight.
            var court = context
            let scale = 5.0
            court.translateBy(x: size.width * 0.3, y: size.height * 0.72)
            court.rotate(by: .degrees(30))
            court.scaleBy(x: scale, y: scale)
            court.translateBy(x: Self.width / 2, y: 0)
            court.fill(Path(CGRect(x: -100, y: -100, width: 200, height: 200)), with: .color(theme.surround(scheme)))
            court.fill(Path(CGRect(x: -Self.width / 2, y: -Self.length, width: Self.width, height: Self.length)), with: .color(theme.court(scheme)))
            let white = GraphicsContext.Shading.color(.white.opacity(scheme == .dark ? 0.8 : 0.95))
            court.stroke(Self.lines, with: white, lineWidth: 1.5 / scale)
            // The net, and its shadow.
            let net = CGRect(x: -Self.width / 2 - 0.9, y: -Self.length / 2, width: Self.width + 1.8, height: 0.13)
            court.fill(Path(net.insetBy(dx: 0, dy: -0.3).offsetBy(dx: 0, dy: 0.36)), with: .color(.black.opacity(0.22)))
            court.fill(Path(net), with: white)
        }
        .accessibilityHidden(true)
    }

    private static let width = 10.97, length = 23.77, alley = 1.37, service = 5.48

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

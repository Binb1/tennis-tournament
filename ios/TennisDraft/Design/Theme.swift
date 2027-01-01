import SwiftUI

/// A tournament's colours, deep enough for white text everywhere (4.5:1 or more on the four of them, by day and by night).
/// The app wears the player's court; a tournament's page wears its own. Views read it with `@Environment(\.theme)`.
/// Raw values are the ones stored in `tournaments.theme`.
struct Theme: Identifiable {
    enum ID: String, CaseIterable {
        case clay, usopen, ao, wimbledon
        case indianwells, miami, montecarlo, madrid, rome, canada, cincinnati, shanghai, paris
        /// The tournaments without a court of their own, by their surface: `Arena` chooses. Not values of `tournaments.theme`.
        case clayOpen, grassOpen, hardTeal, hardGreen, hardNavy, hardViolet, hardSlate

        nonisolated enum Surface { case clay, grass, hard }
        nonisolated var surface: Surface {
            switch self {
            case .clay, .montecarlo, .madrid, .rome, .clayOpen: .clay
            case .wimbledon, .grassOpen: .grass
            default: .hard
            }
        }
    }

    let id: ID
    private let colors: (court: UInt32, surround: UInt32, wall: UInt32, canvas: UInt32)

    /// The playing surface. At night, every colour keeps its hue and loses its light.
    func court(_ scheme: ColorScheme) -> Color { shade(colors.court, scheme, night: 0.28) }
    /// Between the lines and the wall.
    func surround(_ scheme: ColorScheme) -> Color { shade(colors.surround, scheme, night: 0.36) }
    func wall(_ scheme: ColorScheme) -> Color { shade(colors.wall, scheme, night: 0.36) }
    /// The deepest: behind a sheet, under the tab bar, and behind every screen with Increase Contrast.
    func canvas(_ scheme: ColorScheme) -> Color { shade(colors.canvas, scheme, night: 0.6) }

    private func shade(_ hex: UInt32, _ scheme: ColorScheme, night: Double) -> Color {
        scheme == .dark ? Color(hex: hex).mix(with: .black, by: night, in: .device) : Color(hex: hex)
    }

    static subscript(id: ID) -> Theme { all[id]! }
    private static let all = Dictionary(uniqueKeysWithValues: ID.allCases.map { ($0, Theme(id: $0, colors: courts[$0]!)) })

    /// The one place to change the colours of the courts.
    private static let courts: [ID: (court: UInt32, surround: UInt32, wall: UInt32, canvas: UInt32)] = [
        .clay: (0xbf4a22, 0xa43c19, 0x0f4a38, 0x4a190c),
        .usopen: (0x1d57ad, 0x2c6b3c, 0x123f2a, 0x0a2350),
        .ao: (0x0072b8, 0x04528c, 0x0c5a50, 0x062c4f),
        .wimbledon: (0x3b7a2b, 0x2c6322, 0x4a2c7d, 0x0c3019),
        .indianwells: (0x2f62b0, 0x55409a, 0x1f5a44, 0x221a4c),
        .miami: (0x1a66ad, 0x0e666e, 0x0b4a50, 0x06323c),
        .montecarlo: (0xbb4f27, 0xa24120, 0x1b4785, 0x0f284f),
        .madrid: (0xbd4824, 0xa33b1b, 0x8a1f52, 0x470f2b),
        .rome: (0xb3532b, 0x9a4520, 0x1f5a40, 0x12331f),
        .canada: (0x2a5cb0, 0x1d3f80, 0xa31f34, 0x10224d),
        .cincinnati: (0x2560b0, 0x316a3b, 0x1d5230, 0x0d3322),
        .shanghai: (0x6d47ba, 0x4a2c8c, 0x1f6050, 0x241250),
        .paris: (0x33528f, 0x1d2740, 0x3b4f80, 0x0d1426),
        .clayOpen: (0xb24a26, 0x8f381b, 0x24406b, 0x401709),
        .grassOpen: (0x447a34, 0x2f6127, 0x14463a, 0x0e2f16),
        .hardTeal: (0x1c6ca3, 0x0d6361, 0x0b3f45, 0x063034),
        .hardGreen: (0x2160a8, 0x27693f, 0x143f2c, 0x0a2b2b),
        .hardNavy: (0x3560b4, 0x23306b, 0x7d2340, 0x10163a),
        .hardViolet: (0x5f52b5, 0x3b3180, 0x1d5a63, 0x1b1546),
        .hardSlate: (0x3f6685, 0x283c50, 0x8a4a22, 0x101c28),
    ]
}

extension CourtPart {
    /// The court whose colours its cards wear.
    var theme: Theme {
        switch self {
        case .australia: Theme[.ao]
        case .sunshine: Theme[.hardNavy]
        case .clay: Theme[.clay]
        case .grass: Theme[.wimbledon]
        case .summer: Theme[.usopen]
        case .asia: Theme[.shanghai]
        case .indoor: Theme[.paris]
        }
    }

    /// The website's `--court-…` (src/index.css), and as the other courts, deeper at night. White words stand out on all of them.
    func color(_ scheme: ColorScheme) -> Color {
        let hex: UInt32 = switch self {
        case .australia: 0x005798
        case .sunshine: 0x3a52a4
        case .clay: 0xa63f1e
        case .grass: 0x37742a
        case .summer: 0x1852a8
        case .asia: 0x623caf
        case .indoor: 0x33528f
        }
        return scheme == .dark ? Color(hex: hex).mix(with: .black, by: 0.28, in: .device) : Color(hex: hex)
    }
}

extension EnvironmentValues {
    @Entry var theme = Theme[.clay]
}

extension ShapeStyle where Self == Color {
    /// The one accent, the brand's ball yellow: the what I still have to do. Text on it is `ballInk`.
    static var ball: Color { Color(hex: 0xe4e65a) }
    static var ballInk: Color { StadiumLook.ink }
    /// Second-level text: 4.5:1 on the lightest part of a card and of a page.
    static var quiet: Color { .white.opacity(0.84) }
    /// The ground beside the court, on a card: its colour, darker. White and yellow both stand out on it (7:1).
    static var shade: Color { .black.opacity(0.28) }
    /// What an empty field asks for: fainter than what is typed in it.
    static var hint: Color { .white.opacity(0.8) }
    /// Errors, and actions that cannot be undone.
    static var danger: Color { Color(hex: 0xffcfc9) }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double(hex >> 16 & 0xff) / 255,
            green: Double(hex >> 8 & 0xff) / 255,
            blue: Double(hex & 0xff) / 255
        )
    }
}

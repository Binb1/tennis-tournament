import SwiftUI

/// A court: the surface behind every screen, and the accent colour on the cards. The app wears the player's court;
/// a tournament's page wears its own. Views read it with `@Environment(\.theme)`.
/// Raw values are the ones stored in `tournaments.theme`.
struct Theme: Identifiable {
    enum ID: String, CaseIterable {
        case clay, usopen, ao, wimbledon
        case indianwells, miami, montecarlo, madrid, rome, canada, cincinnati, shanghai, paris
    }

    let id: ID
    private let day: Color
    private let night: Color
    /// Buttons, links and marks on a card, which is always dark glass: a light tint of the court.
    let accent: Color

    private init(id: ID, day: UInt32, night: UInt32) {
        self.id = id
        self.day = Color(hex: day)
        self.night = Color(hex: night)
        accent = Color(hex: day).mix(with: .white, by: 0.86)
    }

    /// The playing surface: palette "Natural" in light mode, "Evening" in dark mode. White text on it is always 4.5:1 or more.
    func court(_ scheme: ColorScheme) -> Color { scheme == .dark ? night : day }

    /// The glass of the cards: the court a little deeper by day, a little lighter by night.
    func card(_ scheme: ColorScheme) -> Color { scheme == .dark ? night.mix(with: .white, by: 0.1) : day.mix(with: .black, by: 0.18) }

    /// The glass of a sheet, deeper than its cards.
    func sheet(_ scheme: ColorScheme) -> Color { scheme == .dark ? night : day.mix(with: .black, by: 0.32) }

    /// "Tennis Draft" on the welcome screen.
    static func brand(_ size: CGFloat) -> Font { .custom("Shrikhand-Regular", size: size, relativeTo: .largeTitle) }

    static subscript(id: ID) -> Theme { all[id]! }
    private static let all = Dictionary(uniqueKeysWithValues: ID.allCases.map { ($0, Theme(id: $0, day: courts[$0]!.day, night: courts[$0]!.night)) })

    /// Every court's colour, by day and by night. The one place to change them.
    private static let courts: [ID: (day: UInt32, night: UInt32)] = [
        .clay: (0xae5f3e, 0x542919), .usopen: (0x3f6189, 0x142744), .ao: (0x3a7299, 0x0c2b42), .wimbledon: (0x4a7547, 0x16361f),
        .indianwells: (0x3d6990, 0x102943), .miami: (0x3e7387, 0x0e2d3a), .montecarlo: (0x9b5437, 0x4a2416),
        .madrid: (0xa05e51, 0x4b2722), .rome: (0xa46340, 0x4d2b1a), .canada: (0x4a5e8b, 0x1a2443),
        .cincinnati: (0x365376, 0x11223a), .shanghai: (0x675791, 0x291e42), .paris: (0x1c2c3e, 0x09121f),
    ]
}

extension EnvironmentValues {
    @Entry var theme = Theme[.clay]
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

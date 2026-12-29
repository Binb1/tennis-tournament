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

    /// The playing surface: the brand's court in light mode, palette "Evening" in dark mode. White text on it is always 4.7:1 or more.
    func court(_ scheme: ColorScheme) -> Color { scheme == .dark ? night : day }

    /// The glass of the cards: the court a little deeper by day, a little lighter by night. By day, just enough for 4.5:1 on
    /// a second-level text over my own row of the draw, the lightest place there is.
    func card(_ scheme: ColorScheme) -> Color { scheme == .dark ? night.mix(with: .white, by: 0.1) : day.mix(with: .black, by: 0.24) }

    /// The glass of a sheet, deeper than its cards.
    func sheet(_ scheme: ColorScheme) -> Color { scheme == .dark ? night : day.mix(with: .black, by: 0.32) }

    static subscript(id: ID) -> Theme { all[id]! }
    private static let all = Dictionary(uniqueKeysWithValues: ID.allCases.map { ($0, Theme(id: $0, day: courts[$0]!.day, night: courts[$0]!.night)) })

    /// Every court's colour, by day and by night. The one place to change them.
    private static let courts: [ID: (day: UInt32, night: UInt32)] = [
        .clay: (0xb35635, 0x542919), .usopen: (0x537499, 0x142744), .ao: (0x3476ab, 0x0c2b42), .wimbledon: (0x567d47, 0x16361f),
        .indianwells: (0x5172a8, 0x102943), .miami: (0x4275a6, 0x0e2d3a), .montecarlo: (0xac5b3a, 0x4a2416),
        .madrid: (0xb2573a, 0x4b2722), .rome: (0xa75e3e, 0x4d2b1a), .canada: (0x4c73a8, 0x1a2443),
        .cincinnati: (0x4e73a4, 0x11223a), .shanghai: (0x7b65ac, 0x291e42), .paris: (0x414e67, 0x09121f),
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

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
        accent = Color(hex: day).mix(with: .white, by: 0.6)
    }

    /// The playing surface: palette "Deep" in light mode, "Evening" in dark mode. White text on it is always 4.5:1 or more.
    func court(_ scheme: ColorScheme) -> Color { scheme == .dark ? night : day }

    /// "Tennis Draft" on the welcome screen.
    static func brand(_ size: CGFloat) -> Font { .custom("Shrikhand-Regular", size: size, relativeTo: .largeTitle) }

    static subscript(id: ID) -> Theme { all[id]! }
    private static let all = Dictionary(uniqueKeysWithValues: ID.allCases.map { ($0, Theme(id: $0, day: courts[$0]!.day, night: courts[$0]!.night)) })

    /// Every court's colour, by day and by night. The one place to change them.
    private static let courts: [ID: (day: UInt32, night: UInt32)] = [
        .clay: (0x8a4024, 0x542919), .usopen: (0x213e66, 0x142744), .ao: (0x154468, 0x0c2b42), .wimbledon: (0x25522f, 0x16361f),
        .indianwells: (0x1c4167, 0x102943), .miami: (0x19475b, 0x0e2d3a), .montecarlo: (0x793820, 0x4a2416),
        .madrid: (0x7b3d33, 0x4b2722), .rome: (0x7e4225, 0x4d2b1a), .canada: (0x2b3b67, 0x1a2443),
        .cincinnati: (0x1c3558, 0x11223a), .shanghai: (0x443268, 0x291e42), .paris: (0x0f1c2e, 0x09121f),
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

    init(light: Color, dark: Color) {
        let light = UIColor(light), dark = UIColor(dark)
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }
}

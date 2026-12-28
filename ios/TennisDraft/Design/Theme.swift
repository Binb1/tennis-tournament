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
    private let surface: Color
    /// Buttons, links and marks on a card: the court, deep enough on a light card and light enough on a dark one.
    let accent: Color

    private init(id: ID, surface: Color) {
        self.id = id
        self.surface = surface
        accent = Color(light: surface.mix(with: .black, by: 0.3), dark: surface.mix(with: .white, by: 0.6))
    }

    /// The playing surface, as on the website; darker in dark mode. White text on it is always 4.5:1 or more.
    func court(_ scheme: ColorScheme) -> Color { scheme == .dark ? surface.mix(with: .black, by: 0.35) : surface }

    /// "Tennis Draft" on the welcome screen.
    static func brand(_ size: CGFloat) -> Font { .custom("Shrikhand-Regular", size: size, relativeTo: .largeTitle) }

    static subscript(id: ID) -> Theme { all[id]! }
    private static let all = Dictionary(uniqueKeysWithValues: ID.allCases.map { ($0, Theme(id: $0, surface: Color(hex: hex[$0]!))) })

    private static let hex: [ID: UInt32] = [
        .clay: 0xbc5128, .usopen: 0x3c638e, .ao: 0x1b74b3, .wimbledon: 0x437230,
        .indianwells: 0x3d64a3, .miami: 0x2b6ca6, .montecarlo: 0xad5028, .madrid: 0xb24a27, .rome: 0xa8552e,
        .canada: 0x2f5e9c, .cincinnati: 0x2e5a92, .shanghai: 0x5d4192, .paris: 0x1e2940,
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

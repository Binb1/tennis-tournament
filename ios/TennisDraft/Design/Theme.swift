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
        accent = surface.mix(with: .white, by: 0.6) // cards are always dark glass
    }

    /// The playing surface, as on the website; darker in dark mode. White text on it is always 4.5:1 or more.
    func court(_ scheme: ColorScheme) -> Color { scheme == .dark ? surface.mix(with: .black, by: Self.darkStep) : surface }

    /// "Tennis Draft" on the welcome screen.
    static func brand(_ size: CGFloat) -> Font { .custom("Shrikhand-Regular", size: size, relativeTo: .largeTitle) }

    static subscript(id: ID) -> Theme { all[id]! }
    private static let all = Dictionary(uniqueKeysWithValues: ID.allCases.map { ($0, Theme(id: $0, surface: Color(hex: hex[$0]!))) })

    /// How much darker dark mode paints the court, per palette.
    private static var darkStep: Double { [1: 0.3, 2: 0.25, 3: 0.0][palette]! }

    /// Three palettes to choose from. Debug builds switch with the launch argument `-palette 1|2|3`.
    private static let palette: Int = {
        #if DEBUG
        let chosen = UserDefaults.standard.integer(forKey: "palette")
        return (1...3).contains(chosen) ? chosen : 1
        #else
        return 1
        #endif
    }()

    private static let hex: [ID: UInt32] = tables[palette]!

    private static let tables: [Int: [ID: UInt32]] = [
        1: [
            .clay: 0xae5f3e,
            .usopen: 0x3f6189,
            .ao: 0x3a7299,
            .wimbledon: 0x4a7547,
            .indianwells: 0x3d6990,
            .miami: 0x3e7387,
            .montecarlo: 0x9b5437,
            .madrid: 0xa05e51,
            .rome: 0xa46340,
            .canada: 0x4a5e8b,
            .cincinnati: 0x365376,
            .shanghai: 0x675791,
            .paris: 0x1c2c3e,
        ],
        2: [
            .clay: 0x893f24,
            .usopen: 0x213e66,
            .ao: 0x154468,
            .wimbledon: 0x25522f,
            .indianwells: 0x1c4167,
            .miami: 0x19475b,
            .montecarlo: 0x793820,
            .madrid: 0x7b3d33,
            .rome: 0x7e4225,
            .canada: 0x2b3b67,
            .cincinnati: 0x1c3558,
            .shanghai: 0x443268,
            .paris: 0x0f1c2e,
        ],
        3: [
            .clay: 0x532919,
            .usopen: 0x142744,
            .ao: 0x0c2b42,
            .wimbledon: 0x16361f,
            .indianwells: 0x102943,
            .miami: 0x0e2d3a,
            .montecarlo: 0x4a2416,
            .madrid: 0x4b2722,
            .rome: 0x4d2b1a,
            .canada: 0x1a2443,
            .cincinnati: 0x11223a,
            .shanghai: 0x291e42,
            .paris: 0x09121f,
        ],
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

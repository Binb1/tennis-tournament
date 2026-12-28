import SwiftUI

/// A court style: the website's `html[data-theme]` blocks (src/index.css).
/// Views read it from the environment (`@Environment(\.theme)`). A screen that belongs to a tournament
/// paints that tournament's style with `.environment(\.theme, Theme[id])`.
struct Theme: Identifiable {
    /// Raw values are the ones stored in `tournaments.theme`.
    enum ID: String, CaseIterable {
        case clay, usopen, ao, wimbledon
        case indianwells, miami, montecarlo, madrid, rome, canada, cincinnati, shanghai, paris
    }

    struct Face {
        let name: String
        var width = Font.Width.standard
    }

    /// The scoreboard: landing steps, countdowns.
    struct Board {
        let background, edge, digits, label: Color
    }

    let id: ID
    let court: Color
    /// Around the court lines.
    let outer: Color
    /// Darkest tint of the court: fields, cards, errors.
    let brick: Color
    let chalk: Color
    let ink: Color
    /// "Still in", "won".
    let canvas: Color
    /// The stadium wall behind the top bar.
    let wall: Color
    /// The tournament's colours under the wall, top to bottom, with their height.
    let band: [(color: Color, height: CGFloat)]
    /// Text on chalk buttons.
    let buttonInk: Color
    let board: Board
    let displayFace: Face
    let numberFace: Face
    var uppercase = false

    /// Optic yellow, small accents only. The same on every court.
    static let ball = Color(hex: 0xdce33b)

    var isClay: Bool { [.clay, .montecarlo, .madrid, .rome].contains(id) }

    /// Page titles.
    func display(_ size: CGFloat, relativeTo style: Font.TextStyle = .largeTitle) -> Font {
        .custom(displayFace.name, size: size, relativeTo: style).width(displayFace.width)
    }

    /// Countdowns, scores, points.
    func number(_ size: CGFloat, relativeTo style: Font.TextStyle = .title) -> Font {
        .custom(numberFace.name, size: size, relativeTo: style).width(numberFace.width)
    }

    /// "Tennis Draft": the same face on every court.
    static func brand(_ size: CGFloat) -> Font { .custom("Shrikhand-Regular", fixedSize: size) }

    static subscript(id: ID) -> Theme { all[id]! }
    private static let all = Dictionary(uniqueKeysWithValues: ID.allCases.map { ($0, make($0)) })
}

extension EnvironmentValues {
    @Entry var theme = Theme[.clay]
}

extension Color {
    nonisolated init(hex: UInt32) {
        self.init(
            red: Double(hex >> 16 & 0xff) / 255,
            green: Double(hex >> 8 & 0xff) / 255,
            blue: Double(hex & 0xff) / 255
        )
    }
}

// MARK: - The 13 courts

private extension Theme {
    static func make(_ id: ID) -> Theme {
        switch id {
        case .clay:
            Theme(
                id: id, court: Color(hex: 0xbc5128), outer: Color(hex: 0xbc5128), brick: Color(hex: 0x5e2311),
                chalk: Color(hex: 0xf7f2e8), ink: Color(hex: 0x1e1611), canvas: Color(hex: 0x00503c),
                wall: Color(hex: 0x00503c), band: [(Color(hex: 0xf7f2e8), 2), (Color(hex: 0x0a3a2c), 1)],
                buttonInk: Color(hex: 0x00503c),
                board: Board(background: Color(hex: 0x00503c), edge: Color(hex: 0xf7f2e8), digits: Color(hex: 0xf7f2e8), label: Color(hex: 0xf7f2e8).opacity(0.85)),
                displayFace: shrikhand, numberFace: shrikhand
            )
        case .usopen:
            Theme(
                id: id, court: Color(hex: 0x3c638e), outer: Color(hex: 0x557f49), brick: Color(hex: 0x0f2a4a),
                chalk: .white, ink: Color(hex: 0x0c1a2c), canvas: Color(hex: 0x2c6637),
                wall: Color(hex: 0x0b1f3a), band: [(Color(hex: 0x557f49), 5), (.white, 2)],
                buttonInk: Color(hex: 0x0b1f3a),
                board: Board(background: Color(hex: 0x0b1f3a), edge: Color(hex: 0x0b1f3a), digits: Color(hex: 0xdce33b), label: Color(hex: 0xc9d6e6)),
                displayFace: barlow, numberFace: barlow, uppercase: true
            )
        case .ao:
            Theme(
                id: id, court: Color(hex: 0x1b74b3), outer: Color(hex: 0x0f4f86), brick: Color(hex: 0x062a4d),
                chalk: .white, ink: Color(hex: 0x051a30), canvas: Color(hex: 0x0f6a4a),
                wall: Color(hex: 0x062a4d), band: [(Color(hex: 0x00b4e6), 4)],
                buttonInk: Color(hex: 0x062a4d),
                board: Board(background: Color(hex: 0x062a4d), edge: Color(hex: 0x00b4e6), digits: .white, label: Color(hex: 0x7fdcf6)),
                displayFace: Face(name: "Outfit-Thin_Bold"), numberFace: Face(name: "Outfit-Thin_SemiBold")
            )
        case .wimbledon:
            Theme(
                id: id, court: Color(hex: 0x437230), outer: Color(hex: 0x437230), brick: Color(hex: 0x4f2683),
                chalk: Color(hex: 0xf5efdc), ink: Color(hex: 0x10200c), canvas: Color(hex: 0x0c3b1f),
                wall: Color(hex: 0x0c3b1f), band: [(Color(hex: 0x4f2683), 4), (Color(hex: 0x0c3b1f), 2), (Color(hex: 0x4f2683), 2)],
                buttonInk: Color(hex: 0x0c3b1f),
                board: Board(background: Color(hex: 0x0c3b1f), edge: Color(hex: 0x0c3b1f), digits: Color(hex: 0xf3d36b), label: Color(hex: 0xe8e0c8)),
                displayFace: dmSerif, numberFace: dmSerif
            )
        case .indianwells:
            Theme(
                id: id, court: Color(hex: 0x3d64a3), outer: Color(hex: 0x5b4d8a), brick: Color(hex: 0x1b2d52),
                chalk: .white, ink: Color(hex: 0x111a2b), canvas: Color(hex: 0x1f5a3f),
                wall: Color(hex: 0x1b3a2b), band: [(Color(hex: 0xd9bb8b), 4), (Color(hex: 0xb8905a), 1)],
                buttonInk: Color(hex: 0x1b3a2b),
                board: Board(background: Color(hex: 0x1b3a2b), edge: Color(hex: 0xd9bb8b), digits: Color(hex: 0xecd3a4), label: Color(hex: 0xcfe0d5)),
                displayFace: Face(name: "JosefinSansRoman-Bold"), numberFace: Face(name: "JosefinSansRoman-Bold")
            )
        case .miami:
            Theme(
                id: id, court: Color(hex: 0x2b6ca6), outer: Color(hex: 0x12707a), brick: Color(hex: 0x0d2d4a),
                chalk: .white, ink: Color(hex: 0x06202b), canvas: Color(hex: 0x0c6a60),
                wall: Color(hex: 0x0a3140), band: [(Color(hex: 0xff7f6e), 3), (Color(hex: 0x0a3140), 1), (Color(hex: 0x42cfc4), 2)],
                buttonInk: Color(hex: 0x0a3140),
                board: Board(background: Color(hex: 0x0a3140), edge: Color(hex: 0xff7f6e), digits: Color(hex: 0xff9a8b), label: Color(hex: 0x9fe3dd)),
                displayFace: Face(name: "Limelight-Regular"), numberFace: Face(name: "Limelight-Regular")
            )
        case .montecarlo:
            Theme(
                id: id, court: Color(hex: 0xad5028), outer: Color(hex: 0xad5028), brick: Color(hex: 0x5e2612),
                chalk: Color(hex: 0xf7f2e8), ink: Color(hex: 0x1e1611), canvas: Color(hex: 0x0a3d73),
                wall: Color(hex: 0x0a2d5c), band: [(Color(hex: 0xce1126), 3), (.white, 3)],
                buttonInk: Color(hex: 0x0a2d5c),
                board: Board(background: Color(hex: 0x0a2d5c), edge: Color(hex: 0xce1126), digits: .white, label: Color(hex: 0xbcd0ea)),
                displayFace: Face(name: "PlayfairDisplayItalic-Bold"), numberFace: Face(name: "PlayfairDisplayItalic-Bold")
            )
        case .madrid:
            Theme(
                id: id, court: Color(hex: 0xb24a27), outer: Color(hex: 0xb24a27), brick: Color(hex: 0x561f0f),
                chalk: Color(hex: 0xf7f2e8), ink: Color(hex: 0x1e1110), canvas: Color(hex: 0x7c1049),
                wall: Color(hex: 0x2a0a1f), band: [(Color(hex: 0xe0197d), 4), (Color(hex: 0x2a0a1f), 1)],
                buttonInk: Color(hex: 0x2a0a1f),
                board: Board(background: Color(hex: 0x2a0a1f), edge: Color(hex: 0xe0197d), digits: Color(hex: 0xff6fb5), label: Color(hex: 0xf2c6dc)),
                displayFace: Face(name: "ArchivoRoman-ExtraBold"), numberFace: Face(name: "ArchivoRoman-ExtraBold"), uppercase: true
            )
        case .rome:
            Theme(
                id: id, court: Color(hex: 0xa8552e), outer: Color(hex: 0xa8552e), brick: Color(hex: 0x5c2612),
                chalk: Color(hex: 0xf7f2e8), ink: Color(hex: 0x1d1611), canvas: Color(hex: 0x1a4a33),
                wall: Color(hex: 0x1a3a2a), band: [(Color(hex: 0xf1e9d8), 2), (Color(hex: 0x1a3a2a), 1), (Color(hex: 0x0a8f4a), 2), (Color(hex: 0xf1e9d8), 1), (Color(hex: 0xcf2e3a), 2)],
                buttonInk: Color(hex: 0x1a3a2a),
                board: Board(background: Color(hex: 0x1a3a2a), edge: Color(hex: 0xf1e9d8), digits: Color(hex: 0xf1e9d8), label: Color(hex: 0xcfdcd0)),
                displayFace: Face(name: "CinzelRoman-Bold"), numberFace: Face(name: "CinzelRoman-Bold")
            )
        case .canada:
            Theme(
                id: id, court: Color(hex: 0x2f5e9c), outer: Color(hex: 0x1d3a68), brick: Color(hex: 0x13294b),
                chalk: .white, ink: Color(hex: 0x0d1628), canvas: Color(hex: 0x1e5c3a),
                wall: Color(hex: 0xb0162f), band: [(.white, 4), (Color(hex: 0x7d0e20), 1)],
                buttonInk: Color(hex: 0x9c1229),
                board: Board(background: Color(hex: 0xb0162f), edge: .white, digits: .white, label: Color(hex: 0xffe3e6)),
                displayFace: barlow, numberFace: barlow, uppercase: true
            )
        case .cincinnati:
            Theme(
                id: id, court: Color(hex: 0x2e5a92), outer: Color(hex: 0x3d7644), brick: Color(hex: 0x13284a),
                chalk: .white, ink: Color(hex: 0x0c1626), canvas: Color(hex: 0x256b33),
                wall: Color(hex: 0x13301f), band: [(Color(hex: 0xd52b2b), 4), (.white, 1)],
                buttonInk: Color(hex: 0x13301f),
                board: Board(background: Color(hex: 0x13301f), edge: Color(hex: 0xd52b2b), digits: .white, label: Color(hex: 0xf3b6b0)),
                displayFace: Face(name: "Outfit-Thin_Bold"), numberFace: Face(name: "Outfit-Thin_SemiBold")
            )
        case .shanghai:
            Theme(
                id: id, court: Color(hex: 0x5d4192), outer: Color(hex: 0x422c70), brick: Color(hex: 0x2a1a4a),
                chalk: .white, ink: Color(hex: 0x150d24), canvas: Color(hex: 0x16664a),
                wall: Color(hex: 0x7a1016), band: [(Color(hex: 0xd9ad45), 3), (Color(hex: 0x4a080c), 1)],
                buttonInk: Color(hex: 0x7a1016),
                board: Board(background: Color(hex: 0x7a1016), edge: Color(hex: 0xd9ad45), digits: Color(hex: 0xf2cf6e), label: Color(hex: 0xf6d9d4)),
                displayFace: dmSerif, numberFace: dmSerif
            )
        case .paris:
            Theme(
                id: id, court: Color(hex: 0x1e2940), outer: Color(hex: 0x121826), brick: Color(hex: 0x0b1020),
                chalk: .white, ink: Color(hex: 0x05070c), canvas: Color(hex: 0x1b6446),
                wall: Color(hex: 0x07090f), band: [(Color(hex: 0x8da2c8), 2), (Color(hex: 0x07090f), 2), (Color(hex: 0x3b4a6b), 1)],
                buttonInk: Color(hex: 0x111a2e),
                board: Board(background: Color(hex: 0x07090f), edge: Color(hex: 0x3b4a6b), digits: .white, label: Color(hex: 0x9fb0cf)),
                displayFace: Face(name: "ArchivoRoman-ExtraBold", width: .condensed), numberFace: Face(name: "ArchivoRoman-Bold", width: .condensed), uppercase: true
            )
        }
    }

    static let shrikhand = Face(name: "Shrikhand-Regular")
    static let barlow = Face(name: "BarlowCondensed-Bold")
    static let dmSerif = Face(name: "DMSerifDisplay-Regular")
}

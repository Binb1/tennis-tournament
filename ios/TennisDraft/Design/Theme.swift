import SwiftUI

/// A court: the colour the app is tinted with. The app wears the player's court; a tournament's page wears its own.
/// Views read it with `@Environment(\.theme)`. Raw values are the ones stored in `tournaments.theme`.
struct Theme: Identifiable {
    enum ID: String, CaseIterable {
        case clay, usopen, ao, wimbledon
        case indianwells, miami, montecarlo, madrid, rome, canada, cincinnati, shanghai, paris
    }

    let id: ID
    /// Mid-tone, so white text on it and the colour on dark or light backgrounds both stay readable.
    let color: Color

    /// Optic yellow: a small accent (a dot, a symbol), never text on a light background.
    static let ball = Color(hex: 0xdce33b)

    /// "Tennis Draft" on the welcome screen.
    static func brand(_ size: CGFloat) -> Font { .custom("Shrikhand-Regular", size: size, relativeTo: .largeTitle) }

    static subscript(id: ID) -> Theme { all[id]! }
    private static let all = Dictionary(uniqueKeysWithValues: ID.allCases.map { ($0, Theme(id: $0, color: Color(hex: hex[$0]!))) })

    private static let hex: [ID: UInt32] = [
        .clay: 0xb5502c, .usopen: 0x3a6ea5, .ao: 0x1b74b3, .wimbledon: 0x3f7a2f,
        .indianwells: 0x3d64a3, .miami: 0x2b7a9e, .montecarlo: 0xad5028, .madrid: 0xb24a27, .rome: 0xa8552e,
        .canada: 0xb0162f, .cincinnati: 0x2e5a92, .shanghai: 0x6a4aa5, .paris: 0x4a5f8f,
    ]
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

extension View {
    /// A soft wash of the court's colour at the top of a list, over the system's grouped background.
    func courtWash() -> some View {
        modifier(CourtWash())
    }
}

private struct CourtWash: ViewModifier {
    @Environment(\.theme) private var theme

    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background {
                ZStack(alignment: .top) {
                    Color(.systemGroupedBackground)
                    LinearGradient(colors: [theme.color.opacity(0.4), .clear], startPoint: .top, endPoint: .bottom)
                        .frame(height: 360)
                }
                .ignoresSafeArea()
            }
    }
}

import SwiftUI

/// The ground of a card: a slab of glass in the court's colour, deep enough for white words, with a bright edge where the
/// light falls on it, and its shadow on the page.
struct CardSurface<S: InsettableShape>: View {
    let shape: S
    var light = Color.white
    /// Not raised, it is a plain colour, without glass or shadow: for a ranking, as high as a thousand rows.
    var raised = true
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var opaque

    var body: some View {
        if raised {
            slab
        } else {
            shape.fill(theme.ground(scheme))
                .overlay { shape.strokeBorder(.white.opacity(0.32), lineWidth: 1.5) }
                // The light on its upper edge, drawn no higher than it shows.
                .overlay(alignment: .top) {
                    BrightEdge(shape: shape).frame(height: 90)
                        .mask(alignment: .top) { LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 40) }
                }
        }
    }

    private var slab: some View {
        ZStack {
            if opaque {
                shape.fill(theme.ground(scheme))
            } else {
                // The page under it, bent and lit by the glass, takes the court's colour before the colour itself goes over
                // it: a blue floor under a red card gives a deeper red, never brown or grey.
                Color.clear.glassEffect(.clear, in: shape)
                shape.fill(theme.court(scheme)).blendMode(.color)
                shape.fill(theme.ground(scheme)).opacity(0.74)
            }
            shape.fill(light).blendMode(.multiply)
            BrightEdge(shape: shape)
        }
        .compositingGroup()
        .shadow(color: .black.opacity(0.35), radius: 9, y: 5)
    }
}

/// The light comes from above: the edge shines at the top, and fades down the sides.
private struct BrightEdge<S: InsettableShape>: View {
    let shape: S
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        shape.strokeBorder(.white.opacity(0.9), lineWidth: 1.5)
            .mask {
                let faint = contrast == .increased ? 0.8 : 0.35
                VStack(spacing: 0) {
                    LinearGradient(colors: [.black, .black.opacity(faint)], startPoint: .top, endPoint: .bottom).frame(height: 40)
                    Color.black.opacity(faint)
                }
            }
            .allowsHitTesting(false)
    }
}

extension Theme {
    private static var grounds: [String: Color] = [:]

    /// The court's colour, only as deep as white words need it: 7.8:1.
    func ground(_ scheme: ColorScheme) -> Color {
        let key = "\(id) \(scheme)"
        if let known = Self.grounds[key] { return known }
        func contrast(_ c: Color.Resolved) -> Double {
            1.05 / (0.2126 * Double(c.linearRed) + 0.7152 * Double(c.linearGreen) + 0.0722 * Double(c.linearBlue) + 0.05)
        }
        let court = court(scheme)
        let shades = Array(stride(from: 0, through: 0.5, by: 0.01)).lazy.map { by -> Color.Resolved in
            // Darker, and a little purer: black alone makes the clay brown.
            var c = court.mix(with: .black, by: by, in: .device).resolve(in: EnvironmentValues())
            let grey = (c.red + c.green + c.blue) / 3, pure = 1 + Float(by)
            (c.red, c.green, c.blue) = (max(0, grey + (c.red - grey) * pure), max(0, grey + (c.green - grey) * pure), max(0, grey + (c.blue - grey) * pure))
            return c
        }
        let deep = Color(shades.first { contrast($0) >= 7.8 } ?? shades.last!)
        Self.grounds[key] = deep
        return deep
    }
}

// MARK: - The words

/// On one line when it can be, a little smaller if needed; else on two.
struct CardTitle: View {
    let name: String
    let size: CGFloat

    var body: some View {
        // One hyphen joins two words that are read as one: "Monte-Carlo" never breaks there.
        let name = name.count { $0 == "-" } == 1 ? name.replacing("-", with: "-\u{2060}") : name
        ViewThatFits(in: .horizontal) {
            ForEach([size, size * 0.94, size * 0.88], id: \.self) { size in
                Text(name).font(.display(size, relativeTo: .title)).textCase(.uppercase).lineLimit(1)
            }
            CardName(name, size * 0.94)
        }
    }
}

/// A tournament's name, on one or two lines, smaller rather than cut.
struct CardName: View {
    let name: String
    let size: CGFloat
    @Environment(\.dynamicTypeSize) private var typeSize

    init(_ name: String, _ size: CGFloat) { (self.name, self.size) = (name, size) }

    var body: some View {
        Text(name)
            .font(.display(size, relativeTo: .title))
            .textCase(.uppercase)
            .lineSpacing(-size / 7)
            .lineLimit(typeSize.isAccessibilitySize ? 4 : 2)
            .minimumScaleFactor(0.7)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Under the finger

extension EnvironmentValues {
    @Entry var cardPressed = false
}

/// The card goes down under the finger, and its stadium comes up.
struct CardPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed && !reduceMotion
        configuration.label
            .environment(\.cardPressed, pressed)
            .scaleEffect(pressed ? 0.97 : 1)
            .brightness(configuration.isPressed && reduceMotion ? -0.06 : 0)
            .animation(.snappy(duration: 0.24, extraBounce: 0.12), value: configuration.isPressed)
    }
}

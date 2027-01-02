import SwiftUI

/// The ground of a card and of every pane: a slab in the court's colour, deep enough for white words, with a bright edge where
/// the light falls on it, and its shadow on the page. (Real glass under it looks the same on this calm background, and makes
/// scrolling twice as heavy.)
struct CardSurface<S: InsettableShape>: View {
    let shape: S
    var light = Color.white
    /// Not raised, it has no shadow, and only its upper edge is lit: for a ranking, as high as a thousand rows.
    var raised = true
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let slab = shape.fill(theme.ground(scheme)).colorMultiply(light)
        if raised {
            slab.shadow(color: .black.opacity(0.35), radius: 9, y: 5).overlay { art }.overlay { BrightEdge(shape: shape) }
        } else {
            slab
                .overlay { art }
                .overlay { shape.strokeBorder(.white.opacity(Edge.top * Edge.low), lineWidth: Edge.width) }
                .overlay(alignment: .top) {
                    BrightEdge(shape: shape).frame(height: 90)
                        .mask(alignment: .top) { LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 40) }
                }
        }
    }

    /// The plain slab is deeper: it stays alone with Increase Contrast.
    @ViewBuilder private var art: some View {
        if contrast != .increased { Image(uiImage: CourtArt.card(theme, scheme)).resizable().clipShape(shape).colorMultiply(light) }
    }
}

/// The light on the edge of every card: how white it is at the top, what is left of it lower down, and how wide it is.
private enum Edge { static let top = 0.7, low = 0.35, width: CGFloat = 1.25 }

/// The light comes from above: the edge shines at the top, and fades down the sides.
private struct BrightEdge<S: InsettableShape>: View {
    let shape: S
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let more = contrast == .increased, faint = more ? 0.8 : Edge.low
        shape.strokeBorder(.white.opacity(more ? 0.9 : Edge.top), lineWidth: Edge.width)
            .mask {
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
            .minimumScaleFactor(0.55)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Its marks

/// The category in its colour, the same on every court; a test tournament has none.
struct CategoryChip: View {
    let tournament: Tournament

    var body: some View {
        let test = tournament.test
        Text(test ? String(localized: .tournamentsTest) : tournament.category.label).mark(test ? nil : tournament.category.color)
    }
}

/// How many tournaments of a category a month has: "6 ATP 250". Only a Grand Slam has its colour: the row is the court's.
struct CategoryCount: View {
    let category: Category
    let count: Int

    var body: some View { Text(verbatim: "\(count) \(category.label)").mark(category == .grandSlam ? category.color : nil) }
}

private extension Text {
    /// A small label on a card: dark ink on a colour, or white on what is under it, deeper.
    func mark(_ color: Color?) -> some View {
        font(.text(12, relativeTo: .footnote).weight(.bold)).textCase(.uppercase).lineLimit(1)
            .foregroundStyle(color == nil ? .white : .ballInk)
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background(color ?? .black.opacity(0.3), in: .rect(cornerRadius: 7, style: .continuous))
            .fixedSize()
    }
}

/// "On now", with its breathing dot.
struct OnNow: View {
    var body: some View { YellowMark(words: .tournamentsOnNow, live: true) }
}

/// What is on, or what there is to do. Too low and too small to be taken for a button.
struct YellowMark: View {
    let words: LocalizedStringResource
    var live = false

    var body: some View {
        HStack(spacing: 5) {
            if live { LiveDot(color: .ballInk) }
            Text(words).font(.text(13, relativeTo: .footnote).weight(.semibold)).lineLimit(1)
        }
        .foregroundStyle(.ballInk)
        .padding(.leading, live ? 7 : 9).padding(.trailing, 9).padding(.vertical, 3)
        .background(.ball, in: .capsule)
        .fixedSize()
    }
}

extension Category {
    /// The website's (`CATEGORIES` in src/lib/scoring.ts): light, with dark ink on it.
    var color: Color {
        switch self {
        case .atp250: Color(hex: 0xa3e4c5)
        case .atp500: Color(hex: 0x9fd0f5)
        case .masters1000: Color(hex: 0xd2b8ff)
        case .grandSlam: Color(hex: 0xf6c945)
        }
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
            .animation(.press, value: configuration.isPressed)
    }
}

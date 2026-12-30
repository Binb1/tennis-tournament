#if DEBUG
import SwiftUI

/// EXPERIMENT (x1, x2, x3): a tournament as a clean card, with its whole stadium lying on it. On the left one figure, then
/// the name and one line, always at the same place; the stadium is on the right, or over the words when it is large.
struct StadiumCard: View {
    let variant: CardVariant
    let facts: CardFacts
    /// The next pick: a large card, with its countdown.
    var hero = false
    @State private var mood: ArenaMood
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cardPressed) private var pressed

    init(variant: CardVariant, facts: CardFacts, hero: Bool) {
        (self.variant, self.facts, self.hero) = (variant, facts, hero)
        _mood = State(initialValue: ArenaMood.seen(facts.tournament.id) ?? facts.mood)
    }

    var body: some View {
        let place = ArenaPlace.of(facts.tournament, variant, hero ? .hero : .regular)
        // With very large text, a stadium beside the words has no room; one above them stays.
        let big = typeSize.isAccessibilitySize, shown = !big || place.fromMiddle
        content(place)
            .frame(maxWidth: .infinity, minHeight: shown && !place.fromMiddle ? max(84, place.y + place.reach.height + 9) : 0, alignment: place.fromMiddle ? .topLeading : .leading)
            .background {
                StadiumSurface(variant: variant, light: light)
                    .overlay(alignment: .top) {
                        if shown {
                            ArenaView(place: place, full: mood.full, lively: facts.isLive && !facts.isOver)
                                .colorMultiply(light)
                                .scaleEffect(pressed ? 1.04 : 1, anchor: place.fromMiddle ? .center : .trailing)
                        }
                    }
            }
            .padding(.top, shown ? place.over : 0)
            .foregroundStyle(.white)
            .multilineTextAlignment(.leading)
            .contentShape(.card)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: facts.spoken))
            // What changed since the last look happens in front of the eyes.
            .onScrollVisibilityChange(threshold: 0.6) { if $0 { look() } }
            .onChange(of: facts.mood) { look() }
    }

    /// The lights of the card and of its stadium; never those of the words.
    private var light: Color { Color(white: mood.dark ? 0.56 : 1) }

    private func look() {
        if mood != facts.mood { withAnimation(.easeInOut(duration: 1.6).delay(0.4)) { mood = facts.mood } }
        facts.mood.remember(facts.tournament.id)
    }

    @ViewBuilder private func content(_ place: ArenaPlace) -> some View {
        if place.fromMiddle {
            VStack(alignment: .leading, spacing: 0) {
                Color.clear.frame(height: place.wordsBelow + (variant == .x3 ? -6 : 6))
                if variant == .x3 {
                    words(place).padding(14).frame(maxWidth: .infinity, alignment: .leading).modifier(GlassPlate(light: light)).padding(8)
                } else {
                    words(place).padding(.horizontal, Space.card).padding(.bottom, Space.card)
                }
            }
        } else if variant == .x3 {
            words(place)
                .padding(.vertical, 9)
                .padding(.leading, 8)
                .padding(.trailing, 10)
                .frame(maxHeight: .infinity)
                .modifier(GlassPlate(light: light))
                .padding(6)
                .padding(.trailing, typeSize.isAccessibilitySize ? 0 : place.x + place.reach.width - 4)
        } else {
            words(place)
                .padding(.vertical, 13)
                .padding(.leading, 14)
                .padding(.trailing, typeSize.isAccessibilitySize ? 14 : place.x + place.reach.width + 8)
        }
    }

    // MARK: The words

    @ViewBuilder private func words(_ place: ArenaPlace) -> some View {
        if hero, case .toPick(let round) = facts.moment {
            VStack(alignment: .leading, spacing: 0) {
                StadiumName(name: facts.name, size: 40)
                line("\(facts.category) · \(roundName(round.name))", flag: true).padding(.top, 1)
                countdown(round).padding(.top, 6).padding(.bottom, 8)
                Text(.pickPlayer)
                    .font(.headline).foregroundStyle(.ballInk)
                    .padding(.horizontal, 18).padding(.vertical, 10)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(.ball, in: .rect(cornerRadius: 25, style: .continuous))
            }
        } else {
            AdaptiveStack(spacing: 12) {
                StadiumFigure(facts: facts)
                VStack(alignment: .leading, spacing: 1) {
                    StadiumName(name: facts.name, size: place.fromMiddle ? 34 : 25)
                    if facts.status == nil { line(facts.category, flag: true) } else { state }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func line(_ words: String, flag: Bool) -> some View {
        Text([flag ? facts.tournament.flag : nil, words].compactMap { $0 }.joined(separator: "  "))
            .font(.subheadline.weight(.semibold)).lineLimit(typeSize.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.8)
    }

    /// My player and where he is; what to do has the yellow figure beside it.
    private var state: some View {
        HStack(spacing: 7) {
            if case .inPlay = facts.moment { LiveDot() } else if case .live = facts.moment { LiveDot() }
            if typeSize.isAccessibilitySize {
                Text(facts.line)
            } else {
                ViewThatFits(in: .horizontal) {
                    Text(facts.line)
                    Text(facts.shortLine)
                    Text(facts.shortestLine).minimumScaleFactor(0.75)
                }
                .lineLimit(1)
            }
        }
        .font(.subheadline.weight(.semibold))
    }

    private func countdown(_ round: Round) -> some View {
        let left = facts.leftInTwo(round)
        return HStack(alignment: .firstTextBaseline, spacing: 9) {
            Text(left.big).font(.display(88, relativeTo: .largeTitle)).rolling(left.big, down: true)
            Text(left.small).font(.display(38, relativeTo: .title)).rolling(left.small, down: true)
        }
        .lineLimit(1).minimumScaleFactor(0.5)
        .padding(.vertical, -9) // the font's own air
    }
}

// MARK: - Its parts

/// On one line when it can be, a little smaller if needed; else on two.
struct StadiumName: View {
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

/// The one figure of a card: the day it starts, the round where I am, or the time left to pick. On yellow when something is
/// asked of me.
private struct StadiumFigure: View {
    let facts: CardFacts

    var body: some View {
        let (big, small) = facts.figure, asked = facts.isToDo
        VStack(spacing: -3) {
            Text(big).font(.display(small == nil ? 27 : 32, relativeTo: .title)).lineLimit(1).minimumScaleFactor(0.6)
            if let small { Text(small).font(.text(13, relativeTo: .footnote).weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7) }
        }
        .rolling(big, down: true)
        .textCase(.uppercase)
        .foregroundStyle(asked ? .ballInk : .white)
        .frame(minWidth: 46, minHeight: 54)
        .background { if asked { RoundedRectangle(cornerRadius: 13, style: .continuous).fill(.ball) } }
    }
}

/// x3: a plate of dark glass in the court's colour, with its own fine border.
private struct GlassPlate: ViewModifier {
    let light: Color
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 15, style: .continuous)
        content
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial).environment(\.colorScheme, .dark)
                    shape.fill(theme.ground(scheme).mix(with: .black, by: 0.1, in: .device)).colorMultiply(light).opacity(0.9)
                }
            }
            .overlay { BrightEdge(shape: shape, width: 1, strength: 0.5) }
    }
}

// MARK: - What the card is made of

/// The ground of a card: the court's colour, deep enough for white words, a bright edge where the light falls on it, and
/// its shadow on the page.
struct StadiumSurface: View {
    let variant: CardVariant
    var light = Color.white

    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var opaque

    var body: some View {
        let ground = variant == .x3 ? theme.court(scheme) : theme.ground(scheme)
        if variant == .x2, !opaque {
            // The page under it, bent and lit by the glass, takes the court's colour before the colour itself goes over it:
            // a blue floor under a red card gives a deeper red, never brown or grey.
            Color.clear
                .glassEffect(.clear, in: .card)
                .overlay { RoundedRectangle.card.fill(theme.court(scheme)).blendMode(.color) }
                .overlay { RoundedRectangle.card.fill(ground).opacity(0.62) }
                .overlay { RoundedRectangle.card.fill(light).blendMode(.multiply) }
                .overlay { BrightEdge(shape: .card, width: 1.5, strength: 0.9) }
                .compositingGroup()
                .shadow(color: .black.opacity(0.35), radius: 9, y: 5)
        } else {
            RoundedRectangle.card.fill(ground).colorMultiply(light)
                .overlay { BrightEdge(shape: .card, width: 1.5, strength: 0.62) }
                .background { RoundedRectangle.card.fill(.black).padding(1).shadow(color: .black.opacity(0.5), radius: 8, y: 4) }
        }
    }
}

/// The light comes from above: the edge shines at the top, and fades down the sides.
private struct BrightEdge: View {
    let shape: RoundedRectangle
    let width: CGFloat
    let strength: Double
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        shape.strokeBorder(.white.opacity(contrast == .increased ? 0.9 : strength), lineWidth: width)
            .mask {
                VStack(spacing: 0) {
                    LinearGradient(colors: [.black, .black.opacity(0.35)], startPoint: .top, endPoint: .bottom).frame(height: 40)
                    Color.black.opacity(0.35)
                }
            }
            .allowsHitTesting(false)
    }
}

extension Theme {
    private static var grounds: [String: Color] = [:]

    /// The court's colour, only as deep as white words need it: 7.4:1.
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
        let deep = Color(shades.first { contrast($0) >= 7.4 } ?? shades.last!)
        Self.grounds[key] = deep
        return deep
    }
}

// MARK: - The words of a card

extension CardFacts {
    var isToDo: Bool { switch moment { case .toPick, .join: true; default: false } }

    /// The time left to pick, the round where I am, or the day it starts.
    var figure: (big: String, small: String?) {
        let day = tournament.startsAt?.formatted(.dateTime.day(.defaultDigits)) ?? "–"
        let month = tournament.startsAt?.formatted(.dateTime.month(.abbreviated)).replacing(".", with: "")
        switch moment {
        case .toPick(let round):
            let left = leftInTwo(round).big, number = left.prefix { $0.isNumber }
            return (String(number), left.dropFirst(number.count).trimmingCharacters(in: .whitespaces))
        case .ahead, .join, .finished: return (day, month)
        default: return last.map { (roundShort($0.roundName), nil) } ?? (day, month)
        }
    }

    /// Under the name.
    var line: String {
        if case .toPick(let round) = moment { return "\(status ?? "") · \(roundName(round.name))" }
        return [player, status].compactMap { $0 }.joined(separator: " · ")
    }

    /// The same with only the first letter of his first name.
    var shortestLine: String {
        guard let player, let space = player.firstIndex(of: " ") else { return shortLine }
        return shortLine.replacing(player, with: "\(player.prefix(1)).\(player[space...])")
    }

    /// My player and the time left before the lock, without the words.
    var shortLine: String {
        if case .picked(let round) = moment, let player { return "\(player) · \(left(round))" }
        return player ?? line
    }
}
#endif

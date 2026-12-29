#if DEBUG
import SwiftUI

/// t1. The tournament's own stadium seen from above, coming in from the side. The bigger the tournament, the more tiers it
/// has; a Grand Slam shows its whole bowl. The stands are empty until it is played: then the crowd is in.
struct BowlCard: View {
    let facts: CardFacts
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let slam = facts.isSlam && !typeSize.isAccessibilitySize
        VStack(alignment: .leading, spacing: 3) {
            if slam { Spacer(minLength: 196) }
            CardName(facts.name, slam ? 40 : 28).frame(maxWidth: slam || typeSize.isAccessibilitySize ? .infinity : 214, alignment: .leading)
            Text(facts.datedPlace).font(.subheadline.weight(.medium))
            if facts.status != nil {
                Spacer(minLength: slam ? 14 : 18)
                StatusChips(facts: facts, short: !slam)
            }
        }
        .padding(Space.card)
        .frame(maxWidth: .infinity, minHeight: slam ? 0 : facts.status == nil ? 112 : 150, alignment: .topLeading)
        .background {
            GeometryReader { proxy in
                theme.court(scheme)
                let full = facts.isLive || facts.isWon
                if !typeSize.isAccessibilitySize {
                    if slam {
                        BowlArt(tiers: 3, crowd: full, degrees: 84, points: 0.47).position(x: proxy.size.width / 2, y: 104)
                    } else {
                        BowlArt(tiers: tiers, crowd: full, degrees: [78, 103, 64][facts.luck % 3], points: 0.52)
                            .position(x: proxy.size.width + 34, y: proxy.size.height / 2 + [-8, 6, -14][facts.luck % 3])
                    }
                }
            }
            .lightsOff(facts.isOver)
        }
        .clipShape(.card)
        .glassEdge()
    }

    private var tiers: Int {
        switch facts.tournament.category {
        case .atp250: 1
        case .atp500: 2
        default: 3
        }
    }
}

/// What to do in yellow, or where I am, on chips.
struct StatusChips: View {
    let facts: CardFacts
    /// The time left without its round: beside a picture.
    var short = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        AdaptiveStack(spacing: 8) {
            if let status = facts.status {
                switch facts.moment {
                case .toPick(let round):
                    let left = facts.left(round)
                    Text(status).chip(tint: .ball)
                    ViewThatFits(in: .horizontal) {
                        if !short { Text("\(roundName(round.name)) · \(left)") }
                        Text(left)
                    }
                    .rolling(left, down: true).chip()
                case .join:
                    Text(status).chip(tint: .ball)
                default:
                    HStack(spacing: 7) {
                        if case .inPlay = facts.moment { LiveDot() } else if case .live = facts.moment { LiveDot() }
                        ViewThatFits(in: .horizontal) {
                            Text([facts.player, status].compactMap { $0 }.joined(separator: " · "))
                            if case .picked(let round) = facts.moment, let player = facts.player { Text("\(player) · \(facts.left(round))") }
                            else if !typeSize.isAccessibilitySize { Text(facts.player ?? status) }
                        }
                    }
                    .chip()
                }
            }
        }
    }
}

/// A stadium seen from above, in the colours of its court. `points`: its size, 1 for one as wide as the screen.
struct BowlArt: View {
    let tiers: Int
    let crowd: Bool
    let degrees: Double
    let points: Double
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme

    var body: some View {
        let bowl = Stadium.bowl(theme.id), board = bowl.board.size, turn = Angle.degrees(degrees).radians
        let width = (abs(cos(turn)) * board.width + abs(sin(turn)) * board.height) * points
        let height = (abs(sin(turn)) * board.width + abs(cos(turn)) * board.height) * points
        CardArt.image("bowl \(tiers) \(crowd) \(degrees) \(points)", theme, scheme, size: CGSize(width: width.rounded(), height: height.rounded())) { context, size in
            draw(bowl, in: context, size)
        }
        .accessibilityHidden(true)
    }

    private func draw(_ bowl: Bowl, in context: GraphicsContext, _ size: CGSize) {
        let look = StadiumLook[theme.id], tiers = Array(bowl.tiers.prefix(tiers)), evenOdd = FillStyle(eoFill: true)
        let stands = theme.id == .usopen ? theme.court(scheme) : theme.surround(scheme)
        func tone(_ by: Double) -> GraphicsContext.Shading { .color(stands.mix(with: by < 0 ? .black : .white, by: abs(by), in: .device)) }
        func units(_ context: GraphicsContext, dx: Double = 0, dy: Double = 0) -> GraphicsContext {
            var c = context
            c.translateBy(x: size.width / 2 + dx, y: size.height / 2 + dy)
            c.rotate(by: .degrees(degrees))
            c.scaleBy(x: bowl.scale * points, y: bowl.scale * points)
            return c
        }
        let all = Path { path in tiers.forEach { path.addPath($0.floor) } }
        let rim = StrokeStyle(lineWidth: 2 * Bowl.rim, lineJoin: look.pit.facets == nil ? .round : .miter)

        // Its shadow on the ground, down and to the right.
        var shadow = units(context, dx: 7, dy: 10)
        shadow.opacity = 0.3
        shadow.drawLayer { layer in
            layer.fill(all, with: .color(.black), style: evenOdd)
            layer.stroke(all, with: .color(.black), style: rim)
        }
        let c = units(context)
        c.stroke(all, with: tone(0.3), style: rim)
        for (index, tier) in tiers.enumerated().reversed() {
            let up = 0.07 * Double(index)
            c.fill(tier.floor, with: tone(0.3), style: evenOdd)
            var walkway = c
            walkway.clip(to: tier.floor, style: evenOdd)
            walkway.fill(tier.seats.offsetBy(dx: 7, dy: 9), with: .color(.black.opacity(0.3)), style: evenOdd)
            c.fill(tier.seats, with: tone(-0.42 + up), style: evenOdd)
            var seats = c
            seats.clip(to: tier.seats, style: evenOdd)
            for row in tier.rows { seats.stroke(bowl.outline(row), with: tone(-0.2 + up), style: StrokeStyle(lineWidth: 5.6, dash: [6, 1.6])) }
            c.stroke(tier.stairs, with: tone(0.3), lineWidth: Bowl.stair)
            c.stroke(tier.stairs, with: tone(-0.1), style: StrokeStyle(lineWidth: Bowl.stair, dash: [1.4, 3], dashPhase: -3))
        }
        for tier in tiers { c.stroke(tier.doors, with: tone(-0.65), lineWidth: 11) }
        if crowd {
            var people = c
            people.clip(to: all, style: evenOdd)
            for seat in bowl.seats {
                people.fill(Path(ellipseIn: CGRect(x: seat.x - seat.radius, y: seat.y - seat.radius, width: 2 * seat.radius, height: 2 * seat.radius)), with: .color(look.seated[seat.person]))
            }
        }
        c.fill(bowl.outline(Bowl.wall + 2), with: .color(.white.opacity(0.85)))
        c.fill(bowl.outline(Bowl.wall), with: .color(theme.wall(scheme)))
        let pit = bowl.outline(0)
        c.fill(pit, with: .color(theme.surround(scheme)))

        // The court, in points of the screen the bowl is made for.
        var court = c
        court.scaleBy(x: 1 / bowl.scale, y: 1 / bowl.scale)
        let w = Bowl.court.width / 2, h = Bowl.court.height / 2, side = 0.75 * w, service = 0.539 * h
        court.fill(Path(CGRect(x: -w, y: -h, width: 2 * w, height: 2 * h)), with: .color(theme.court(scheme)))
        // The shade of the stands on it.
        c.fill(pit.subtracting(pit.applying(moved(dx: 9, dy: 12))), with: .color(.black.opacity(0.24)))
        let stroke = points < 0.2 ? 1.0 : 2.1 // as an emblem, or as a picture
        let lines = Path { path in
            path.addRect(CGRect(x: -w, y: -h, width: 2 * w, height: 2 * h))
            for x in [-side, side] { path.addLines([CGPoint(x: x, y: -h), CGPoint(x: x, y: h)]) }
            for y in [-service, service] { path.addLines([CGPoint(x: -side, y: y), CGPoint(x: side, y: y)]) }
            path.addLines([CGPoint(x: 0, y: -service), CGPoint(x: 0, y: service)])
        }
        court.stroke(lines, with: .color(.white.opacity(scheme == .dark ? 0.85 : 0.96)), lineWidth: stroke / points)
        let net = Path { $0.addLines([CGPoint(x: -w - 8, y: 0), CGPoint(x: w + 8, y: 0)]) }
        court.stroke(net.offsetBy(dx: 3, dy: -4), with: .color(.black.opacity(0.3)), lineWidth: 5)
        court.stroke(net, with: .color(.white), lineWidth: 1.25 * stroke / points)
    }

    /// A move on the screen, in the units of the turned bowl.
    private func moved(dx: Double, dy: Double) -> CGAffineTransform {
        let turn = Angle.degrees(degrees).radians, scale = Stadium.bowl(theme.id).scale * points
        return CGAffineTransform(translationX: (cos(turn) * dx + sin(turn) * dy) / scale, y: (cos(turn) * dy - sin(turn) * dx) / scale)
    }
}
#endif

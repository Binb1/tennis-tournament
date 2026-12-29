import SwiftUI

/// The stadium of the court's tournament, seen from above, with its crowd and the name on the court.
struct Stadium: View {
    /// A wave going once round the bowl.
    struct Wave { let start: Date, duration: Double }

    /// Time that only passes while the crowd is drawn, from its first frame: a stall delays the crowd, it does not skip it.
    final class Clock {
        private(set) var now = Date(timeIntervalSinceReferenceDate: 0)
        private var last: Date?

        func tick(_ date: Date) -> Date {
            if let last { now += min(1 / 30, max(0, date.timeIntervalSince(last))) }
            last = date
            return now
        }
    }

    /// When the crowd starts to come in; nil: everyone is seated.
    var arrival: Date?
    var wave: Wave?
    /// The clock `arrival` and `wave` are set on; nil: the real one.
    var clock: Clock?
    @Environment(\.theme) private var theme

    /// Each tournament's bowl is only worked out once.
    static func bowl(_ id: Theme.ID) -> Bowl {
        if let bowl = bowls[id] { return bowl }
        let bowl = Bowl(StadiumLook[id])
        bowls[id] = bowl
        return bowl
    }
    private static var bowls: [Theme.ID: Bowl] = [:]

    var body: some View {
        let look = StadiumLook[theme.id], bowl = Self.bowl(theme.id)
        ZStack {
            Canvas { context, size in
                context.toUnits(of: bowl, in: size)
                drawStands(of: bowl, look, in: context)
                context.scaleBy(x: 1 / bowl.scale, y: 1 / bowl.scale)
                drawCourt(in: context)
            }
            TimelineView(.animation(paused: arrival == nil && wave == nil)) { timeline in
                Canvas { context, size in
                    context.toUnits(of: bowl, in: size)
                    drawCrowd(of: bowl, look, in: context, at: clock?.tick(timeline.date) ?? timeline.date)
                }
            }
        }
        .aspectRatio(bowl.board.size, contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: "Tennis Draft"))
    }

    // MARK: The stadium. The sun is at the top left.

    private func drawStands(of bowl: Bowl, _ look: StadiumLook, in context: GraphicsContext) {
        let cream = GraphicsContext.Shading.color(StadiumLook.cream), ink = GraphicsContext.Shading.color(StadiumLook.ink)
        let concrete = GraphicsContext.Shading.color(look.concrete), seats = GraphicsContext.Shading.color(look.seats)
        let evenOdd = FillStyle(eoFill: true), stairs = StrokeStyle(lineWidth: Bowl.stair, dash: [1, 3.4], dashPhase: -3)
        func rim(_ width: Double) -> StrokeStyle { StrokeStyle(lineWidth: width, lineJoin: look.pit.facets == nil ? .round : .miter) }

        // The rim is a thick stroke around all the tiers, drawn before them.
        let all = Path { path in bowl.tiers.forEach { path.addPath($0.floor) } }
        var shadow = context
        shadow.opacity = 0.35
        shadow.translateBy(x: 16, y: 20)
        shadow.drawLayer { layer in
            layer.fill(all, with: ink, style: evenOdd)
            layer.stroke(all, with: ink, style: rim(2 * Bowl.rim + 6))
        }
        context.stroke(all, with: cream, style: rim(2 * Bowl.rim))
        context.stroke(all, with: concrete, style: rim(2 * Bowl.rim - 8))
        for tier in bowl.tiers { context.stroke(tier.ribs, with: cream, style: StrokeStyle(lineWidth: 11, dash: [1.6, 22.4])) }

        // Each tier hides the end of the one above it, so from the outside in.
        for (index, tier) in bowl.tiers.enumerated().reversed() {
            context.fill(tier.floor, with: concrete, style: evenOdd)
            if index > 0 { // its shadow on its walkway
                var walkway = context
                walkway.clip(to: tier.floor, style: evenOdd)
                walkway.fill(tier.seats.offsetBy(dx: 7, dy: 9), with: .color(StadiumLook.ink.opacity(0.3)), style: evenOdd)
            }
            context.fill(tier.seats, with: seats, style: evenOdd)
            context.stroke(tier.stairs, with: concrete, lineWidth: Bowl.stair)
            context.stroke(tier.stairs, with: .color(look.seats.opacity(0.75)), style: stairs)
        }
        for tier in bowl.tiers { context.stroke(tier.doors, with: .color(look.doors), lineWidth: 11) }
        context.fill(bowl.outline(Bowl.wall + 1.5), with: cream)
        context.fill(bowl.outline(Bowl.wall), with: .color(look.wall))
        context.stroke(bowl.boards, with: .color(StadiumLook.cream.opacity(0.8)), lineWidth: 2.7)
        let pit = bowl.outline(0), court = Bowl.court.applying(CGAffineTransform(scaleX: 1 / bowl.scale, y: 1 / bowl.scale))
        context.fill(pit, with: .color(look.surround))
        context.fill(Path(CGRect(x: -court.width / 2, y: -court.height / 2, width: court.width, height: court.height)), with: .color(theme.court(.light)))
        context.fill(pit.subtracting(pit.offsetBy(dx: 20, dy: 26)), with: .color(StadiumLook.ink.opacity(0.26)))
    }

    /// Lines, name and net, from the centre of the court.
    private func drawCourt(in context: GraphicsContext) {
        let cream = GraphicsContext.Shading.color(StadiumLook.cream)
        let court = CGRect(x: -Bowl.court.width / 2, y: -Bowl.court.height / 2, width: Bowl.court.width, height: Bowl.court.height)
        var lines = Path(court)
        for x in [-79.5, 79.5] { lines.addLines([CGPoint(x: x, y: court.minY), CGPoint(x: x, y: court.maxY)]) }
        for y in [-123.7, 123.7] { lines.addLines([CGPoint(x: -79.5, y: y), CGPoint(x: 79.5, y: y)]) }
        for (y, end) in [(court.minY, court.minY + 10), (court.maxY, court.maxY - 10)] { lines.addLines([CGPoint(x: 0, y: y), CGPoint(x: 0, y: end)]) }
        context.stroke(lines, with: cream, lineWidth: 4)
        context.draw(Image(.courtName), in: CGRect(x: -67.5, y: -110.9, width: 134.98, height: 222.6))
        let net = Path { $0.addLines([CGPoint(x: court.minX - 7, y: 0), CGPoint(x: court.maxX + 7, y: 0)]) }
        context.stroke(net, with: .color(StadiumLook.ink), lineWidth: 8)
        context.stroke(net, with: cream, lineWidth: 2.6)
    }

    // MARK: The crowd

    /// One path per colour, so that the 1,400 people of a frame are only 15 fills. A wave lights up those it lifts.
    private func drawCrowd(of bowl: Bowl, _ look: StadiumLook, in context: GraphicsContext, at now: Date) {
        var shadows = Path()
        var seated = Array(repeating: Path(), count: look.seated.count), standing = seated
        for seat in bowl.seats {
            var size = seat.radius, up = 0.0
            if let arrival {
                // All around the bowl, everyone a little early or late; each pops in.
                let here = min(1, (now.timeIntervalSince(arrival) - seat.turn * 0.42 - seat.luck * 0.18) / 0.15)
                if here <= 0 { continue }
                size *= here * (2.1 - 1.1 * here)
            }
            if let wave {
                let crest = now.timeIntervalSince(wave.start) / wave.duration * 1.2 - 0.1
                let near = max(0, 1 - abs(crest - seat.turn) / 0.09)
                up = near * near * (3 - 2 * near)
            }
            let radius = size * (1 + up * 0.34)
            shadows.addCircle(x: seat.x + 1.2 + up * 3, y: seat.y + 1.5 + up * 3.4, radius: radius)
            let x = seat.x + seat.out.dx * up * 3.6, y = seat.y + seat.out.dy * up * 3.6
            if up > 0.25 { standing[seat.person].addCircle(x: x, y: y, radius: radius) } else { seated[seat.person].addCircle(x: x, y: y, radius: radius) }
        }
        context.fill(shadows, with: .color(StadiumLook.ink.opacity(0.5)))
        for (path, color) in zip(seated + standing, look.seated + look.standing) { context.fill(path, with: .color(color)) }
    }
}

private extension GraphicsContext {
    /// Draws in stadium units from the centre of the court from here on.
    mutating func toUnits(of bowl: Bowl, in size: CGSize) {
        let points = size.width / bowl.board.width // of the screen the bowl is made for
        scaleBy(x: points, y: points)
        translateBy(x: -bowl.board.minX, y: -bowl.board.minY)
        scaleBy(x: bowl.scale, y: bowl.scale)
    }
}

private extension Path {
    mutating func addCircle(x: Double, y: Double, radius: Double) {
        addEllipse(in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
    }
}

#Preview {
    ScrollView(.horizontal) {
        HStack {
            ForEach(Theme.ID.allCases, id: \.self) { id in
                Stadium().environment(\.theme, Theme[id]).background(StadiumLook[id].ground)
            }
        }
    }
}

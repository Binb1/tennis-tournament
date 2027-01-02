import SwiftUI

/// The whole season on one line, by date: thick up to the ball, which is today; then thin and pale, the line to come. Its colours are
/// the courts of each part of the year, its gold marks the Grand Slams. A finger on it goes through the tournaments: the white mark is
/// the chosen one.
struct SeasonLine: View {
    /// The tournaments of the year, in order.
    let stops: [Stop]
    let now: Date
    let chosen: UUID
    /// The tournament of today: the mark is then round the ball.
    let today: UUID
    let choose: (UUID) -> Void
    /// A tap on the ball.
    let back: () -> Void
    @State private var width = 0.0
    @Environment(\.cardScheme) private var scheme

    /// Half the ball, which goes past the ends of the line.
    private static let ball = 11.0
    /// How high the middle of the line is.
    private static let middle = 17.0

    private var first: Date { stops[0].tournament.startsAt! }
    /// The day a tournament ends is not known: the last one lasts a week.
    private var end: Date { stops.last!.tournament.startsAt! + 7 * 86400 }

    /// Where a moment is on the line.
    private func x(_ date: Date) -> Double {
        Self.ball + max(0, width - 2 * Self.ball) * min(1, max(0, date.timeIntervalSince(first) / end.timeIntervalSince(first)))
    }

    /// Where each tournament is: those that start on the same day share the time until the next ones, so that a finger finds them all.
    private var places: [Double] {
        let days = stops.map { Calendar.current.startOfDay(for: $0.tournament.startsAt!) }
        return stops.indices.map { place in
            let from = days.firstIndex(of: days[place])!, next = days.firstIndex { $0 > days[place] } ?? stops.count
            let start = x(stops[from].tournament.startsAt!), stop = next < stops.count ? x(stops[next].tournament.startsAt!) : x(end)
            return start + (stop - start) * Double(place - from) / Double(next - from)
        }
    }

    var body: some View {
        let places = places, at = stops.firstIndex { $0.id == chosen } ?? 0, home = chosen == today
        line(places)
            .overlay(alignment: .topLeading) {
                Capsule().fill(.white.opacity(home ? 0 : 1)).stroke(.white, lineWidth: 2.5)
                    .frame(width: home ? 27 : 6, height: home ? 27 : 30)
                    .compositingGroup()
                    .shadow(color: .black.opacity(0.6), radius: 3)
                    .position(x: home ? x(now) : places[at], y: Self.middle)
                    .animation(.press, value: chosen)
            }
            .frame(height: 51)
            .onGeometryChange(for: Double.self) { $0.size.width } action: { width = $0 }
            .contentShape(.rect)
            .gesture(DragGesture(minimumDistance: 0).onChanged { finger in
                if abs(finger.startLocation.x - x(now)) < Self.ball + 2, abs(finger.translation.width) < 4 { return back() }
                let near = stops.indices.min { abs(places[$0] - finger.location.x) < abs(places[$1] - finger.location.x) }!
                choose(stops[near].id)
            })
            .padding(.horizontal, -Self.ball)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .accessibilityElement()
            .accessibilityLabel(Text(Self.progress(stops)))
            .accessibilityValue(Text(verbatim: [stops[at].place, stops[at].tournament.startsAt?.formatted(.dateTime.day().month(.wide))].compactMap { $0 }.joined(separator: ", ")))
            .accessibilityAdjustableAction { way in
                let to = way == .increment ? at + 1 : at - 1
                if stops.indices.contains(to) { choose(stops[to].id) }
            }
    }

    /// How far the season has gone: "22 of 58 played".
    static func progress(_ stops: [Stop]) -> LocalizedStringResource {
        let played = stops.count(where: \.isOver)
        return played > 0 ? .tournamentsSeasonPlayed(count: played, total: String(stops.count)) : .tournamentsToPlay(count: stops.count)
    }

    private func line(_ places: [Double]) -> some View {
        // Each part of the year goes from its first tournament to the first one of the next part.
        let parts = Dictionary(grouping: stops, by: \.part).map { part, list in (part: part, from: list[0].tournament.startsAt!) }.sorted { $0.from < $1.from }
        return Canvas { context, size in
            let middle = Self.middle, today = x(now)
            for (index, part) in parts.enumerated() {
                // A hair of nothing between two parts.
                let from = x(part.from), to = index + 1 < parts.count ? x(parts[index + 1].from) - 2 : x(end), color = part.part.color(scheme)
                if today < to { context.fill(Path(CGRect(x: max(from, today), y: middle - 2, width: to - max(from, today), height: 4)), with: .color(color.mix(with: .white, by: 0.5))) }
                if today > from { context.fill(Path(CGRect(x: from, y: middle - 5, width: min(to, today) - from, height: 10)), with: .color(color.mix(with: .white, by: 0.3))) }
            }
            /// On the line, in a hair of nothing too.
            func mark(_ shape: (_ grown: Double) -> Path, _ color: Color) {
                var hole = context
                hole.blendMode = .destinationOut
                hole.fill(shape(2), with: .color(.black))
                context.fill(shape(0), with: .color(color))
            }
            for (stop, place) in zip(stops, places) where stop.tournament.category == .grandSlam && abs(place - today) > Self.ball + 3 { // not half under the ball
                mark({ Path(roundedRect: CGRect(x: place - 2, y: middle - 9, width: 4, height: 18).insetBy(dx: -$0, dy: 0), cornerRadius: 2) }, Category.grandSlam.color)
            }
            mark({ Path(ellipseIn: CGRect(x: today - Self.ball, y: middle - Self.ball, width: 2 * Self.ball, height: 2 * Self.ball).insetBy(dx: -$0, dy: -$0)) }, .ball)

            // The first letter of each month, in its middle.
            let calendar = Calendar.current
            var month = calendar.dateInterval(of: .month, for: first)!
            while month.start < end {
                let current = month.contains(now), letter = calendar.veryShortStandaloneMonthSymbols[calendar.component(.month, from: month.start) - 1]
                context.draw(
                    Text(letter.uppercased()).font(.subheadline.weight(current ? .bold : .regular)).foregroundStyle(current ? .white : .quiet),
                    at: CGPoint(x: (x(month.start) + x(month.end)) / 2, y: size.height), anchor: .bottom
                )
                month = calendar.dateInterval(of: .month, for: month.end)!
            }
        }
    }
}

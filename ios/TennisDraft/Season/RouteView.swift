import SwiftUI

/// Route: my season on a globe, as large as the screen allows, and the chosen stop on one card under it.
struct RouteView: View {
    /// The tournaments of the year, in order.
    let stops: [Stop]
    let list: TournamentList
    let now: Date
    let zoom: Namespace.ID
    /// nil: where I am now, with the whole globe in sight.
    @Binding var picked: UUID?
    let choose: (UUID, String) -> Void
    /// The globe was turned by hand.
    @State private var turned = false
    /// The height of the card: the globe has the rest, and the page scrolls only if the words are large.
    @State private var card = 0.0
    @Environment(\.pageRoom) private var room

    var body: some View {
        let mine = stops.filter { $0.entry != nil }, today = today(mine), waiting = waiting
        let chosen = stops.first { $0.id == picked } ?? today
        VStack(spacing: Space.item) {
            Group { if card > 0 { globe(chosen, waiting: waiting?.id) } else { Color.clear } }.frame(height: max(290, room - card - Space.item))
            VStack(spacing: 0) {
                // Under the globe, which turns as they are tapped.
                steps(mine, chosen, away: chosen.id != today.id || turned).sensoryFeedback(.selection, trigger: picked)
                RowDivider()
                StopCard(stop: chosen, list: list, now: now, room: waiting != nil)
            }
            .pane()
            .matchedTransitionSource(id: chosen.id, in: zoom)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { card = $0 }
        }
        .onCourtRow()
    }

    /// The first of my tournaments that waits for a pick.
    private var waiting: Stop? { stops.first { $0.entry != nil && list.roundToPick(in: $0.tournament, now: now) != nil } }

    /// Where I am now: what waits for me, else what I still play, else what comes next; then the same with the tournaments of others.
    private func today(_ mine: [Stop]) -> Stop {
        func next(_ stops: [Stop]) -> Stop? { stops.first(where: \.isOn) ?? stops.first { !$0.isOver } }
        return waiting ?? next(mine.filter { $0.entry?.alive == true }) ?? next(stops) ?? mine.last ?? stops.last!
    }

    /// From edge to edge: a close globe is as wide as the cards.
    private func globe(_ chosen: Stop, waiting: UUID?) -> some View {
        let pins = stops.compactMap { stop in
            stop.point.map { point in
                let kind: GlobePin.Kind = stop.entry == nil ? .other : stop.id == waiting || stop.stillIn ? .now : stop.run?.won == true ? .won : stop.run != nil ? .done : .mine
                return GlobePin(id: stop.id, point: point, name: stop.place, tournament: stop.tournament, kind: kind)
            }
        }
        let legs = stops.filter { $0.entry != nil && $0.point != nil }
        // The whole globe first. Once I choose a stop the camera comes closer, and more where there are many, as in Europe.
        let crowd = chosen.point.map { from in pins.count { hypot(($0.point.longitude - from.longitude) * 0.7, $0.point.latitude - from.latitude) < 9 } } ?? 0
        let close: GlobeView.Closeness? = picked == nil ? nil : crowd > 5 ? .nearest : crowd > 2 ? .nearer : .near
        return GlobeView(pins: pins, route: legs.map(\.id), done: legs.count(where: \.isOver), chosen: chosen.id, close: close, turned: $turned) { id in
            turned = false
            choose(id, "globe")
        }
        .padding(.horizontal, -Space.card)
    }

    /// The arrows go through my tournaments; without any, through all of them.
    private func steps(_ mine: [Stop], _ chosen: Stop, away: Bool) -> some View {
        let at = stops.firstIndex { $0.id == chosen.id } ?? 0, path = Set((mine.isEmpty ? stops : mine).map(\.id))
        return HStack(spacing: 0) {
            arrow("chevron.left", .tourPrevious, to: stops[..<at].last { path.contains($0.id) })
            Group {
                if away {
                    Button { withAnimation(.arrive) { (picked, turned) = (nil, false) } } label: { Text(.tourBackToNow).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 44).contentShape(.rect) }
                        .buttonStyle(.pressable)
                } else if let place = mine.firstIndex(where: { $0.id == chosen.id }) {
                    Text(.tourStop(n: "\(place + 1)", total: "\(mine.count)")).font(.subheadline).foregroundStyle(.quiet)
                }
            }
            .frame(maxWidth: .infinity)
            arrow("chevron.right", .tourFollowing, to: stops[(at + 1)...].first { path.contains($0.id) })
        }
    }

    private func arrow(_ symbol: String, _ name: LocalizedStringResource, to stop: Stop?) -> some View {
        Button { if let stop { choose(stop.id, "arrows") } } label: {
            Image(systemName: symbol).font(.headline).frame(width: 56, height: 46).contentShape(.rect)
        }
        .buttonStyle(.pressable)
        .disabled(stop == nil)
        .opacity(stop == nil ? 0.35 : 1)
        .accessibilityLabel(Text(name))
    }
}

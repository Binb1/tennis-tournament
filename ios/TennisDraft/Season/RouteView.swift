import SwiftUI

/// Route: my season on a globe, as large as the screen allows, and under it the line of the year and the tournaments side by side.
struct RouteView: View {
    /// The tournaments of the year, in order.
    let stops: [Stop]
    let list: TournamentList
    let now: Date
    let zoom: Namespace.ID
    /// nil: where I am now, with the whole globe in sight.
    @Binding var picked: UUID?
    let choose: (UUID?, String) -> Void
    /// The globe was turned by hand.
    @State private var turned = false
    /// The height of what is under the globe, which has the rest: the page scrolls only if the words are large.
    @State private var under = 0.0
    @Environment(\.pageRoom) private var room

    var body: some View {
        let today = today
        VStack(spacing: 0) { // less than 220, and Apple's credit goes; the map stops at the margin of a card over the words
            Group { if under > 0 { globe(stops.first { $0.id == picked } ?? today) } else { Color.clear } }.frame(height: max(220, room - under))
            StopPicker(stops: stops, list: list, now: now, zoom: zoom, today: today, picked: picked, away: picked != nil || turned, choose: choose) {
                withAnimation(.arrive) { (picked, turned) = (nil, false) }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { under = $0 }
        }
        .onCourtRow()
    }

    /// The first of my tournaments that waits for a pick.
    private var waiting: Stop? { stops.first { $0.entry != nil && list.roundToPick(in: $0.tournament, now: now) != nil } }

    /// Where I am now: what waits for me, else what I still play, else what comes next; then the same with the tournaments of others.
    private var today: Stop {
        func next(_ stops: [Stop]) -> Stop? { stops.first(where: \.isOn) ?? stops.first { !$0.isOver } }
        return waiting ?? next(stops.filter { $0.entry?.alive == true }) ?? next(stops) ?? stops.last { $0.entry != nil } ?? stops.last!
    }

    /// From edge to edge: a close globe is as wide as the cards.
    private func globe(_ chosen: Stop) -> some View {
        let waiting = waiting?.id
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
}

/// How far the season has gone, its line, and the tournaments as cards: the finger goes through them on either, and the other follows.
/// The globe goes there once the finger stays on one.
private struct StopPicker: View {
    let stops: [Stop]
    let list: TournamentList
    let now: Date
    let zoom: Namespace.ID
    let today: Stop
    /// The stop of the globe.
    let picked: UUID?
    /// The globe does not show where I am now.
    let away: Bool
    let choose: (UUID?, String) -> Void
    let back: () -> Void
    /// The stop under the finger, before the globe goes there, and by which way: "swipe" or "line".
    @State private var passing: (id: UUID, from: String)?
    /// The cards move under the finger, or run on after it.
    @State private var swiped = false
    @Environment(\.pageRoom) private var room

    var body: some View {
        let chosen = stops.first { $0.id == passing?.id ?? picked } ?? today
        VStack(alignment: .leading, spacing: room < 460 ? 8 : Space.item) { // an iPhone SE
            HStack(spacing: Space.item) {
                Text(SeasonLine.progress(stops)).font(.headline).accessibilityHidden(true) // the line says it
                Spacer(minLength: 0)
                Button { passing = nil; back() } label: { Text(.tourBackToNow).chip().contentShape(.rect.inset(by: -7)) }.buttonStyle(.pressable)
                    .opacity(away || chosen.id != today.id ? 1 : 0).animation(.arrive, value: away || chosen.id != today.id)
                    .accessibilityHidden(!away && chosen.id == today.id)
            }
            .lineLimit(1).minimumScaleFactor(0.7)
            SeasonLine(stops: stops, now: now, chosen: chosen.id, today: today.id) { pass($0, "line", chosen) } back: { passing = nil; back() }
            // As high as the chosen card: they all are, but when the words are very large.
            StopCard(stop: chosen, list: list, now: now).hidden()
                .overlay { row(chosen).padding(.horizontal, -Space.card) }
        }
        .sensoryFeedback(.selection, trigger: chosen.id)
        .task(id: passing?.id) {
            guard let stop = passing, (try? await Task.sleep(for: .seconds(0.25))) != nil else { return }
            choose(stop.id == today.id ? nil : stop.id, stop.from)
            passing = nil
        }
    }

    private func pass(_ id: UUID, _ from: String, _ chosen: Stop) { if id != chosen.id { withAnimation(.move) { passing = (id, from) } } }

    private func row(_ chosen: Stop) -> some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: Space.card / 2) {
                ForEach(stops) { stop in
                    StopCard(stop: stop, list: list, now: now)
                        .matchedTransitionSource(id: stop.id, in: zoom)
                        // On the edge of the screen, a card only comes to the middle.
                        .allowsHitTesting(stop.id == chosen.id)
                        .contentShape(.card)
                        .onTapGesture { pass(stop.id, "swipe", chosen) }
                        .containerRelativeFrame(.horizontal)
                        .scrollTransition(.interactive) { card, phase in card.opacity(phase.isIdentity ? 1 : 0.6) }
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, Space.card, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned(limitBehavior: .alwaysByOne)) // further, there is the line
        // Only what the finger does is a choice: on its way to another card, it chooses none of those it passes.
        .scrollPosition(id: Binding { chosen.id } set: { if let id = $0, swiped { pass(id, "swipe", chosen) } })
        .onScrollPhaseChange { _, phase in swiped = [.tracking, .interacting, .decelerating].contains(phase) }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
    }
}

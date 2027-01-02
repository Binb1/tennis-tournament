import SwiftUI

/// The year on one line, a place for each tournament in order: what it gave me as a bar in the colour of its court, and a dot for
/// those to come (src/components/season/YearLine.tsx).
struct YearLine: View {
    let stops: [Stop]
    let now: Date
    let choose: (UUID) -> Void
    /// The inside of the card.
    @State private var room = 0.0
    @Environment(\.cardScheme) private var scheme

    /// How high the best tournament of the year stands.
    private static let height = 112.0
    /// How wide a place is: a short year fills the card, a long one scrolls.
    private var width: Double { max(22, room / Double(stops.count)) }

    var body: some View {
        let top = Double(max(60, stops.compactMap { $0.run?.points }.max() ?? 0))
        // After the last one that began.
        let today = stops.firstIndex { $0.tournament.status == .registration }
        Section {
                ScrollViewReader { proxy in
                    ScrollView(.horizontal) {
                        HStack(alignment: .bottom, spacing: 0) {
                            ForEach(Array(stops.enumerated()), id: \.element.id) { place, stop in
                                column(stop, top: top, opens: place == 0 || month(stop) != month(stops[place - 1]), today: place == today).id(stop.id)
                            }
                        }
                        .padding(.horizontal, Space.card)
                    }
                    .scrollIndicators(.hidden)
                    .padding(.horizontal, -Space.card)
                    .onGeometryChange(for: Double.self) { $0.size.width } action: { room = $0 }
                    .onAppear { proxy.scrollTo((today.map { stops[$0] } ?? stops.last)?.id, anchor: .center) }
                }
        } header: {
            VStack(alignment: .leading, spacing: 2) {
                CourtHeader(.tourYear)
                let counts = counts
                if !counts.isEmpty { Text(counts).font(.subheadline).foregroundStyle(.quiet) }
            }
        }
    }

    private func month(_ stop: Stop) -> Int { stop.tournament.startsAt.map { Calendar.current.component(.month, from: $0) } ?? 0 }

    private var counts: String {
        let mine = stops.filter { $0.entry != nil }
        let (over, on, ahead) = (mine.count(where: \.isOver), mine.count(where: \.stillIn), mine.count { $0.tournament.status == .registration })
        return [over > 0 ? String(localized: .tourFinished(count: over)) : nil, on > 0 ? String(localized: .tourPlaying(count: on)) : nil, ahead > 0 ? String(localized: .tourComing(count: ahead)) : nil]
            .compactMap { $0 }.joined(separator: " · ")
    }

    private func column(_ stop: Stop, top: Double, opens: Bool, today: Bool) -> some View {
        return Button { choose(stop.id) } label: {
            VStack(spacing: 0) {
                VStack(spacing: 4) {
                    Spacer(minLength: 0)
                    if let run = stop.run {
                        if run.points >= 10 { Text(run.points, format: .number).font(.display(14, relativeTo: .caption2)).fixedSize() }
                        UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4, style: .continuous)
                            .fill(run.won ? .white : stop.ground.color(scheme).mix(with: .white, by: 0.3))
                            .frame(width: 14, height: max(4, Double(run.points) / top * Self.height))
                    } else {
                        // Mine: a ring. Those of others: a small dot.
                        Circle().fill(.white.opacity(stop.entry == nil ? 0.4 : 0)).stroke(.white, lineWidth: stop.entry != nil ? 2 : 0)
                            .frame(width: stop.entry == nil ? 5 : 9, height: 9).padding(.bottom, -4.5)
                    }
                }
                .frame(height: Self.height + 24)
                Rectangle().fill(.white.opacity(0.25)).frame(height: 1)
                Color.clear.frame(height: 24)
            }
            .frame(width: width)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge) // the place is narrow: the results below say the same
        .background(alignment: .leading) { if opens { Rectangle().fill(.white.opacity(0.14)).frame(width: 0.5) } }
        .overlay(alignment: .leading) { if today { Capsule().fill(.ball).frame(width: 2.5).padding(.bottom, 24).accessibilityHidden(true) } }
        .overlay(alignment: .bottomLeading) {
            if opens, let start = stop.tournament.startsAt {
                let current = Calendar.current.isDate(start, equalTo: now, toGranularity: .month)
                Text(start.formatted(.dateTime.month(.abbreviated)).replacing(".", with: "").firstCapitalized)
                    .font(.caption.weight(current ? .bold : .regular)).foregroundStyle(current ? .white : .quiet).fixedSize().padding(.leading, 3)
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityLabel(Text(verbatim: [stop.place, stop.tournament.startsAt?.formatted(.dateTime.day().month(.wide)), stop.run.map { String(localized: .stakePts(n: "\($0.points)")) }].compactMap { $0 }.joined(separator: ", ")))
    }
}

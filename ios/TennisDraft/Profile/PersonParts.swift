import SwiftUI

// What my profile and the page of another player share (src/components/season/Person.tsx).

/// X and Instagram.
struct SocialLinks: View {
    let x, instagram: String?

    var body: some View {
        if x != nil || instagram != nil {
            AdaptiveStack(spacing: 8) {
                if let x { link("X", x, "https://x.com/\(x)") }
                if let instagram { link("Instagram", instagram, "https://instagram.com/\(instagram)") }
            }
        }
    }

    @ViewBuilder private func link(_ network: String, _ handle: String, _ address: String) -> some View {
        if let url = URL(string: address) {
            Link(destination: url) { Text(verbatim: "\(network) @\(handle)").chip().contentShape(.rect.inset(by: -7)) }.buttonStyle(.pressable)
        }
    }
}

/// A section's title, with what goes with it at the other end of the line.
struct AsideHeader<Aside: View>: View {
    let title: String
    @ViewBuilder let aside: Aside

    var body: some View {
        AdaptiveStack(spacing: Space.item) {
            CourtHeader(title).frame(maxWidth: .infinity, alignment: .leading)
            aside
        }
    }
}

/// The years of someone's seasons, when there are several.
struct YearTabs: View {
    let years: [Int]
    @Binding var year: Int

    var body: some View {
        if years.count > 1 { TextTabs(tabs: years.map { ($0, LocalizedStringResource(stringLiteral: String($0))) }, selection: $year).onCourtRow() }
    }
}

/// A season in numbers: the place and the points, then what they are made of. Two rows of a card.
struct SeasonNumbers: View {
    let me: Ranked
    /// The players in the ranking.
    let players: Int
    /// Nobody has played in this season yet: all at 0, and no place.
    let preSeason: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let row = me.row, bonus = row.winnerBonus + row.championBonus
        let tied = me.tied && !preSeason ? " · \(String(localized: .seasonTied))" : "", extra = bonus > 0 ? " · \(String(localized: .profileBonus(n: "\(bonus)")))" : ""
        AdaptiveStack(alignment: .top, spacing: Space.card) {
            BigFigure(value: me.rank, label: String(localized: .seasonOutOf(count: players)) + tied) { preSeason ? "–" : rankOrdinal($0) }
            BigFigure(value: row.points, label: String(localized: .seasonPoints) + extra)
        }
        .padding(.top, 2)
        // Four on a line; two when the words are larger.
        let columns = typeSize.isAccessibilitySize ? 1 : typeSize > .xLarge ? 2 : 4
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6, alignment: .top), count: columns), spacing: Space.item) {
            figure(row.tournamentsPlayed, .profilePlayed)
            figure(row.roundsWon, .profileRoundsWon, row.roundPoints)
            figure(row.tournamentsWon, .profileWon, row.winnerBonus)
            figure(row.championsPredicted, .profileChampions, row.championBonus)
        }
        .padding(.horizontal, columns == 4 ? -6 : 0)
    }

    private func figure(_ value: Int, _ label: LocalizedStringResource, _ points: Int = 0) -> some View {
        BigFigure(value: value, label: String(localized: label), note: points > 0 ? String(localized: .profilePlusPts(n: "\(points)")) : nil, size: 40)
    }
}

// MARK: - The stadiums

/// Every stadium someone played in, as small cards in the colour of their court, the latest first; of mine, also those to come.
struct Stadiums: View {
    private enum Tab { case played, ahead }
    /// How many show before "Show all".
    private static let many = 12

    let stops: [Stop]
    let mine: Bool
    /// Where the page of a tournament grows from.
    let zoom: Namespace.ID
    @State private var chosen: Tab?
    @State private var all = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let played = Array(stops.filter { $0.run != nil }.reversed()), ahead = stops.filter { $0.entry != nil && $0.run == nil }
        let tab = chosen ?? (played.isEmpty && mine ? .ahead : .played)
        let list = tab == .played ? played : ahead
        Section {
            if mine {
                TextTabs(
                    tabs: [(.played, .playerPlayed(count: played.count)), (.ahead, .playerComing(count: ahead.count))],
                    selection: Binding { tab } set: { (chosen, all) = ($0, false) }
                )
                .onCourtRow()
            }
            if list.isEmpty {
                Text(tab == .played ? .playerNoStadium : .playerNoneAhead).frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Space.card).padding(.vertical, Space.row).pane().onCourtRow()
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: typeSize.isAccessibilitySize ? 2 : 3), spacing: 8) {
                    ForEach(all ? list : Array(list.prefix(Self.many))) { stop in
                        CardLink(opened: OpenedTournament(tournament: stop.tournament), zoom: zoom) { StadiumTile(stop: stop) }
                    }
                }
                .onCourtRow()
            }
            if list.count > Self.many {
                Button(all ? .tourShowLess : .tourShowAll(count: list.count)) { withAnimation(.move) { all.toggle() } }.buttonStyle(.secondary).onCourtRow()
            }
        } header: {
            AsideHeader(title: String(localized: mine ? .playerMyStadiums : .playerStadiums)) {
                if !mine { Text(.playerPlayedOf(count: played.count, total: "\(stops.count)")).font(.subheadline).foregroundStyle(.quiet) }
            }
        }
    }
}

/// A stadium on a small card: where it is, how far I went there and what it gave, or the day it starts.
private struct StadiumTile: View {
    let stop: Stop
    /// The same line for a long name, written smaller: the cards of a row are as tall as each other.
    @ScaledMetric(relativeTo: .headline) private var nameHeight = 26

    var body: some View {
        VStack(spacing: 2) {
            StadiumPicture(tournament: stop.tournament, size: CGSize(width: 92, height: 76)).padding(.bottom, 4)
            Text(stop.place).font(.display(21, relativeTo: .headline)).textCase(.uppercase).minimumScaleFactor(0.6).frame(height: nameHeight)
            line.font(.subheadline).minimumScaleFactor(0.7)
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 6).padding(.top, 8).padding(.bottom, 10)
        .pane()
        .environment(\.theme, stop.ground.theme)
        .contentShape(.card)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: spoken))
    }

    @ViewBuilder private var line: some View {
        if let run = stop.run {
            let text = [run.won ? String(localized: .tournamentsStateWinner) : run.steps.last.map { roundShort($0.round) }, "\(run.points)"].compactMap { $0 }.joined(separator: " · ")
            if run.won {
                Text(text).fontWeight(.semibold).foregroundStyle(.ballInk).padding(.horizontal, 7).background(.white, in: .rect(cornerRadius: 7, style: .continuous))
            } else {
                HStack(spacing: 5) {
                    if stop.stillIn { LiveDot(color: .ball) }
                    Text(text)
                }
            }
        } else {
            Text(stop.tournament.startsAt.map { $0.formatted(.dateTime.day().month(.abbreviated)) } ?? String(localized: .commonDateTbd))
        }
    }

    private var spoken: String {
        let day = stop.tournament.startsAt?.formatted(.dateTime.day().month(.wide))
        let reached = stop.run.flatMap { run in run.won ? String(localized: .tournamentsStateWinner) : run.steps.last.map { roundName($0.round) } }
        return [stop.tournament.shortName, day, reached, stop.run.map { String(localized: .stakePts(n: "\($0.points)")) }].compactMap { $0 }.joined(separator: ", ")
    }
}

/// The stadium of a tournament, still, as large as it fits in a box.
private struct StadiumPicture: View {
    let tournament: Tournament
    let size: CGSize

    var body: some View {
        let arena = Arena(tournament), height = arena.photo?.height ?? 1
        // A photo, or the picture of the rows: the box of what the eye sees, in the units of the arena.
        let seen = arena.flat?.seen ?? CGRect(x: -0.5, y: -height / 2, width: 1, height: height)
        let points = min(size.width / seen.width, size.height / seen.height)
        ArenaView(place: ArenaPlace(
            arena: arena, points: points, degrees: arena.flat == nil ? 0 : ArenaFlat.row,
            x: size.width / 2 + seen.midX * points, y: size.height / 2 - seen.midY * points
        ))
        .frame(width: size.width, height: size.height)
    }
}

// MARK: - The players

/// The players someone picks the most, and how often they won for them. Nothing when everyone was picked once.
struct MostPicked: View {
    let stops: [Stop]

    private struct Pick: Identifiable {
        let name: String
        let country: String?
        let count, won: Int
        var id: String { name }
    }

    private var top: [Pick] {
        let played = stops.flatMap { $0.run?.steps ?? [] }.filter { $0.player != nil && $0.result != nil }
        let picks = Dictionary(grouping: played) { $0.player! }.map { name, steps in
            Pick(name: name, country: steps[0].country, count: steps.count, won: steps.count { $0.result == .won })
        }
        let top = picks.sorted { ($1.count, $1.won, $0.name) < ($0.count, $0.won, $1.name) }.prefix(4)
        return top.first.map { $0.count > 1 } == true ? Array(top) : []
    }

    var body: some View {
        let top = top
        if !top.isEmpty {
            Section {
                ForEach(top) { pick in
                    AdaptiveStack(spacing: Space.item) {
                        HStack(spacing: Space.item) {
                            FlagDisc(country: pick.country, name: pick.name, size: 34)
                            Text(pick.name).font(.headline).lineLimit(2)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        HStack(spacing: Space.header) {
                            HStack(spacing: 3) {
                                ForEach(0..<min(pick.count, 8), id: \.self) { Capsule().fill(.white.opacity($0 < pick.won ? 1 : 0.28)).frame(width: 5, height: 15) }
                            }
                            .accessibilityHidden(true)
                            Text(.playerWonOf(won: pick.won, count: "\(pick.count)")).font(.subheadline).monospacedDigit().foregroundStyle(.quiet)
                        }
                        .layoutPriority(1)
                    }
                    .accessibilityElement(children: .combine)
                }
            } header: {
                CourtHeader(.playerMostPicked)
            }
        }
    }
}

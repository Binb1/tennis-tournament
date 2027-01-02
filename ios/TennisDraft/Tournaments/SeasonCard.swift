import SwiftUI

/// "Your season", as on the website (src/components/season/MySeason.tsx): my points, my place, the gap to the one to beat, and the
/// year on one line. It opens the results of the Season tab. Its figures come after the page: the card keeps their room.
struct SeasonCard: View {
    let list: TournamentList
    let now: Date
    @Environment(SeasonStore.self) private var seasons
    @Environment(BlockedPlayers.self) private var blocked
    @Environment(\.openTab) private var openTab

    /// Too short a season for a line, with less.
    private static let least = 5

    /// `rank`: none before the season. `rival`: number 1; or the next one, when I am number 1.
    private struct Standing {
        var points = 0, players = 100
        var rank: Int?
        var rival: SeasonRow?
    }

    var body: some View {
        let counted = list.tournaments.filter { !$0.test && $0.status != .draft && $0.startsAt != nil }
        let year = Tour.current(counted.map { (Self.year($0), $0.status == .finished) }, today: Calendar.utc.component(.year, from: now))
        let season = counted.filter { Self.year($0) == year }
        let me = standing(year), failed = seasons.season == nil && seasons.seasonError != nil
        if season.count >= (failed ? Self.least : 1) {
            Section {
                Button {
                    Analytics.track(.seasonCardOpened)
                    (seasons.year, seasons.tab) = (year, .results)
                    openTab(.season)
                } label: {
                    VStack(alignment: .leading, spacing: Space.line) {
                        if failed {
                            Text(progress(season)).font(.subheadline)
                        } else if let me {
                            figures(me, season)
                        } else {
                            figures(Standing(), season).skeleton()
                        }
                        if season.count >= Self.least { SeasonLine(season: season, now: now).padding(.top, Space.item) }
                    }
                    .accessibilityElement(children: .combine)
                }
            } header: { CourtHeader(.tournamentsYourSeason) }
        }
    }

    private static func year(_ tournament: Tournament) -> Int { Calendar.utc.component(.year, from: tournament.startsAt!) }

    private func standing(_ year: Int) -> Standing? {
        guard let data = seasons.season else { return nil }
        let ranked = data.everyone[year] ?? [], me = ranked.first { $0.id == seasons.userID }
        return Standing(
            points: me?.row.points ?? 0, players: ranked.count, rank: data.isPreSeason(year) ? nil : me?.rank,
            rival: ranked.first { $0.id != seasons.userID }?.row
        )
    }

    private func progress(_ season: [Tournament]) -> String {
        let played = season.count { $0.status == .finished }
        return String(localized: played > 0 ? .tournamentsSeasonPlayed(count: played, total: String(season.count)) : .tournamentsToPlay(count: season.count))
    }

    @ViewBuilder private func figures(_ me: Standing, _ season: [Tournament]) -> some View {
        AdaptiveStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(.tournamentsPoints(count: me.points)).font(.display(34, relativeTo: .title)).textCase(.uppercase).rolling(me.points).frame(maxWidth: .infinity, alignment: .leading)
            if let rank = me.rank {
                Text(verbatim: rankOrdinal(rank)).font(.display(34, relativeTo: .title)).textCase(.uppercase).rolling(rank)
                Text(.seasonOutOf(count: me.players)).font(.subheadline)
            } else {
                Text(.tournamentEntries(count: me.players)).font(.subheadline)
            }
        }
        .lineLimit(1).minimumScaleFactor(0.7)
        AdaptiveStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(progress(season)).layoutPriority(1)
            if me.rank != nil, let rival = me.rival {
                let gap = me.points - rival.points, name = blocked.name(of: rival.userID, rival.name)
                Text(gap == 0 ? .tournamentsLevel(name: name) : gap < 0 ? .tournamentsBehind(count: -gap, name: name) : .tournamentsAhead(count: gap, name: name))
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .font(.subheadline).foregroundStyle(.quiet)
        .lineLimit(1).minimumScaleFactor(0.75)
    }
}

/// The whole season on one line, by date: thick up to the ball, which is today; then thin and pale, the line to come. Its colours are
/// the courts of each part of the year, its gold marks the start of the Grand Slams.
private struct SeasonLine: View {
    /// With their dates.
    let season: [Tournament]
    let now: Date
    @Environment(\.cardScheme) private var scheme

    /// Half the ball, which goes past the ends of the line.
    private static let ball = 11.0

    var body: some View {
        let starts = season.map { $0.startsAt! }, first = starts.min()!
        // The day a tournament ends is not known: the last one lasts a week.
        let length = starts.max()!.timeIntervalSince(first) + 7 * 86400
        // Each part of the year goes from its first tournament to the first one of the next part.
        let parts = Dictionary(grouping: season, by: CourtPart.init).map { part, list in (part: part, from: list.map { $0.startsAt! }.min()!) }.sorted { $0.from < $1.from }
        Canvas { context, size in
            /// Where a moment is on the line.
            func x(_ date: Date) -> Double { Self.ball + (size.width - 2 * Self.ball) * min(1, max(0, date.timeIntervalSince(first) / length)) }
            let middle = Self.ball + 1, today = x(now), end = size.width - Self.ball
            for (index, part) in parts.enumerated() {
                // A hair of nothing between two parts.
                let from = x(part.from), to = index + 1 < parts.count ? x(parts[index + 1].from) - 2 : end, color = part.part.color(scheme)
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
            for slam in season where slam.category == .grandSlam {
                mark({ Path(roundedRect: CGRect(x: x(slam.startsAt!) - 2, y: middle - 9, width: 4, height: 18).insetBy(dx: -$0, dy: 0), cornerRadius: 2) }, Category.grandSlam.color)
            }
            mark({ Path(ellipseIn: CGRect(x: today - Self.ball, y: middle - Self.ball, width: 2 * Self.ball, height: 2 * Self.ball).insetBy(dx: -$0, dy: -$0)) }, .ball)

            // The first letter of each month, in its middle.
            let calendar = Calendar.current
            var month = calendar.dateInterval(of: .month, for: first)!
            while month.start < first + length {
                let current = month.contains(now), letter = calendar.veryShortStandaloneMonthSymbols[calendar.component(.month, from: month.start) - 1]
                context.draw(
                    Text(letter.uppercased()).font(.subheadline.weight(current ? .bold : .regular)).foregroundStyle(current ? .white : .quiet),
                    at: CGPoint(x: (x(month.start) + x(month.end)) / 2, y: size.height), anchor: .bottom
                )
                month = calendar.dateInterval(of: .month, for: month.end)!
            }
        }
        .frame(height: 50)
        .padding(.horizontal, -Self.ball)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityHidden(true)
    }
}

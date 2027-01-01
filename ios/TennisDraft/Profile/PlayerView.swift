import Supabase
import SwiftUI

/// The page of another player, opened from a ranking.
struct PlayerPage: Hashable {
    let id: UUID
    /// Their real name, even once blocked.
    let name: String
    /// Where they were seen, for a report: a tournament, a season, a league.
    let place: String
}

extension View {
    /// Opens the `PlayerPage`s of a stack.
    func opensPlayers() -> some View {
        navigationDestination(for: PlayerPage.self) { PlayerView(player: $0).trackScreen("player") }
    }
}

/// Another player's season, and how it compares with mine (src/pages/Player.tsx).
struct PlayerView: View {
    let player: PlayerPage
    @State private var store: PlayerStore
    @State private var chosen: Int?
    @Namespace private var zoom
    @Environment(SeasonStore.self) private var seasons
    @Environment(BlockedPlayers.self) private var blocked

    init(player: PlayerPage) {
        self.player = player
        _store = State(initialValue: PlayerStore(id: player.id))
    }

    private var name: String { blocked.name(of: player.id, player.name) }

    var body: some View {
        CourtPage {
            header
        } content: {
            OfflineNote(since: [store.offlineSince, seasons.seasonOffline, seasons.tourOffline].compactMap { $0 }.min())
            if let error = store.error ?? seasons.tourError { ErrorRow(message: error) { await load() } }
            if store.deleted {
                Section { Text(.playerNotFound) }
            } else if let theirs = store.tour, let mine = seasons.tour {
                season(theirs, mine)
            } else if store.error == nil, seasons.tourError == nil {
                LoadingView()
            }
        }
        .animation(.arrive, value: store.tour == nil || seasons.tour == nil)
        .barTitle(name)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                PlayerMenu(id: player.id, name: player.name, place: player.place) { Label(.playerMore, systemImage: "ellipsis") }
            }
        }
        .opensTournaments(userID: seasons.userID, zoom: zoom)
        .refreshable { await load() }
        .task { await seasons.loadSeason() }
        .task { await seasons.loadTour() }
        .task { await store.load() }
    }

    private func load() async {
        async let theirs: Void = store.load()
        async let mine: Void = seasons.loadTour(refresh: true)
        async let season: Void = seasons.loadSeason(refresh: true)
        _ = await (theirs, mine, season)
    }

    /// The current year, and those they played in: the tournaments to come are theirs to tell.
    private func years(_ tour: Tour) -> [Int] { tour.years.filter { year in year == tour.current || tour.stops(of: year).contains { $0.run != nil } } }

    /// First the year of the ranking they were opened from.
    private func year(_ tour: Tour) -> Int { chosen ?? seasons.year.flatMap { years(tour).contains($0) ? $0 : nil } ?? tour.current }

    /// Their line in the ranking of a season.
    private func rank(in year: Int) -> Ranked? { seasons.season?.everyone[year]?.first { $0.id == player.id } }
    private func preSeason(_ year: Int) -> Bool { seasons.season?.isPreSeason(year) ?? true }

    /// The name, the place in the season, where they are still in, and the links; a blocked player has none.
    private var header: some View {
        PageHeader(title: name) {
            if let tour = store.tour {
                let rank = preSeason(year(tour)) ? nil : rank(in: year(tour)), live = tour.stops(of: year(tour)).filter(\.stillIn).map(\.place)
                VStack(spacing: 2) {
                    Text(rank.map { .playerRankOf(rank: rankOrdinal($0.rank)) } ?? .playerReady)
                    if !live.isEmpty { Text(.playerStillIn(places: live.formatted(.list(type: .and)))) }
                }
                .font(.subheadline).foregroundStyle(.quiet).multilineTextAlignment(.center)
            }
            if !blocked.isBlocked(player.id) { SocialLinks(x: store.x, instagram: store.instagram) }
        }
    }

    @ViewBuilder private func season(_ theirs: Tour, _ mine: Tour) -> some View {
        let year = year(theirs), stops = theirs.stops(of: year)
        YearTabs(years: years(theirs), year: Binding { year } set: { chosen = $0 })
        if let rank = rank(in: year) {
            Section { SeasonNumbers(me: rank, players: seasons.season?.everyone[year]?.count ?? 0, preSeason: preSeason(year)) } header: { CourtHeader(String(localized: .seasonTitle(year: "\(year)"))) }
        }
        Versus(mine: mine.stops(of: year), theirs: stops, name: name).id(year)
        Stadiums(stops: stops, mine: false, zoom: zoom).id(year)
        MostPicked(stops: stops)
        Text(.playerSecret).courtNote()
    }
}

/// What the page of another player reads: who they are, and their tour. The seasons and my own tour come from the `SeasonStore`.
@Observable
private final class PlayerStore {
    private nonisolated struct Who: Decodable, Sendable {
        let x_handle, instagram_handle, deleted_at: String?
    }

    let id: UUID
    private(set) var tour: Tour?
    private(set) var x: String?
    private(set) var instagram: String?
    /// No such player, or the account is deleted.
    private(set) var deleted = false
    private(set) var error: String?
    private(set) var offlineSince: Date?

    init(id: UUID) { self.id = id }

    func load() async {
        do {
            let ((who, tour), since) = try await Offline.read {
                async let who: [Who] = supabase.from("profiles").select("x_handle, instagram_handle, deleted_at").eq("id", value: id).execute().value
                async let tour = Tour.load(userID: id)
                return try await (who.first, tour)
            }
            (x, instagram) = (who?.x_handle, who?.instagram_handle)
            deleted = who == nil || who?.deleted_at != nil
            self.tour = tour
            offlineSince = since
            error = nil
        } catch {
            if !wasCancelled(error) { self.error = errorText(error) }
        }
    }
}

// MARK: - You two

/// Me against them, in the tournaments we both finished: a bar for each, from the middle.
private struct Versus: View {
    /// How many tournaments show before "Show all".
    private static let many = 7

    private struct Duel: Identifiable {
        let stop: Stop
        let me, them: Int
        var id: UUID { stop.id }
    }

    let mine, theirs: [Stop]
    let name: String
    @State private var all = false

    private var duels: [Duel] {
        let runs = Dictionary(theirs.compactMap { stop in stop.run.map { (stop.id, $0.points) } }, uniquingKeysWith: { a, _ in a })
        return mine.filter(\.isOver).compactMap { stop in
            guard let me = stop.run?.points, let them = runs[stop.id] else { return nil }
            return Duel(stop: stop, me: me, them: them)
        }
        .reversed()
    }

    var body: some View {
        let duels = duels, top = max(1, duels.flatMap { [$0.me, $0.them] }.max() ?? 1)
        let level = duels.count { $0.me == $0.them }
        Section {
            if duels.isEmpty {
                Text(.playerNeverBoth)
            } else {
                VStack(spacing: Space.item) {
                    AdaptiveStack(alignment: .top, spacing: Space.card) {
                        BigFigure(value: duels.count { $0.me > $0.them }, label: String(localized: .playerYouBetter), size: 64)
                        BigFigure(value: duels.count { $0.me < $0.them }, label: String(localized: .playerTheyBetter(name: name)), size: 64)
                    }
                    Text([String(localized: .playerPointsBoth(count: duels.count)), level > 0 ? String(localized: .playerLevel(count: level)) : nil].compactMap { $0 }.joined(separator: " · "))
                        .font(.subheadline).foregroundStyle(.quiet).multilineTextAlignment(.center)
                    VStack(spacing: 6) {
                        ForEach(all ? duels : Array(duels.prefix(Self.many))) { DuelRow(stop: $0.stop, me: $0.me, them: $0.them, top: top, name: name) }
                    }
                }
                if duels.count > Self.many {
                    Button(all ? .tourShowLess : .tourShowAll(count: duels.count)) { withAnimation(.move) { all.toggle() } }.fontWeight(.semibold)
                }
            }
        } header: {
            CourtHeader(.playerYouTwo)
        }
    }
}

/// My points, the place, their points. The better bar is whole, the other one faint.
private struct DuelRow: View {
    let stop: Stop
    let me, them, top: Int
    let name: String
    @ScaledMetric(relativeTo: .subheadline) private var height = 24
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: 8) {
            bar(me, left: true, better: me >= them)
            Text(stop.place).fontWeight(.semibold).minimumScaleFactor(0.7).frame(width: typeSize.isAccessibilitySize ? 130 : 104)
            bar(them, left: false, better: them >= me)
        }
        .font(.subheadline)
        .lineLimit(1)
        .frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(stop.place), \(String(localized: .tourYou)) \(me), \(name) \(them)"))
    }

    private func bar(_ points: Int, left: Bool, better: Bool) -> some View {
        GeometryReader { half in
            let corners = left ? RectangleCornerRadii(topLeading: 4, bottomLeading: 4) : RectangleCornerRadii(bottomTrailing: 4, topTrailing: 4)
            HStack(spacing: 7) {
                if left { number(points, better) }
                UnevenRoundedRectangle(cornerRadii: corners, style: .continuous).fill(.white.opacity(better ? 0.9 : 0.35))
                    .frame(width: max(3, half.size.width * 0.66 * Double(points) / Double(top)), height: 13)
                if !left { number(points, better) }
            }
            .frame(width: half.size.width, height: half.size.height, alignment: left ? .trailing : .leading)
        }
    }

    private func number(_ points: Int, _ better: Bool) -> some View {
        Text(points, format: .number).monospacedDigit().fontWeight(better ? .bold : .regular).foregroundStyle(better ? .white : .quiet).fixedSize()
    }
}

import Foundation

/// The season ranking, my tour and my leagues, read once for the Season, Leagues and Profile tabs.
@Observable
final class SeasonStore {
    let userID: UUID
    private(set) var season: SeasonData?
    private(set) var seasonError: String?
    /// When the season shown comes from the offline copy: from when.
    private(set) var seasonOffline: Date?
    private(set) var leagues: [League]?
    private(set) var leaguesError: String?
    /// When the leagues shown come from the offline copy: from when.
    private(set) var leaguesOffline: Date?
    /// The year the Season tab shows, which the profile can choose too; nil: the current one.
    var year: Int?
    /// The tab of the season, which the profile can choose too.
    var tab = Tab.route
    enum Tab { case route, results, ranking }
    /// The tournaments of the year and what I did in them.
    private(set) var tour: Tour?
    private(set) var tourError: String?
    /// When the tour shown comes from the offline copy: from when.
    private(set) var tourOffline: Date?
    private var tourReadAt = Date.distantPast
    /// A league's page shows both.
    var leagueOffline: Date? { [leaguesOffline, seasonOffline].compactMap { $0 }.min() }

    init(userID: UUID) { self.userID = userID }

    /// Reads it unless it is already there (`refresh`: again, as after a pull down).
    func loadSeason(refresh: Bool = false) async {
        guard refresh || season == nil else { return }
        do {
            let (loaded, since) = try await Offline.read { try await SeasonData.load() }
            season = loaded
            seasonOffline = since
            seasonError = nil
        } catch {
            if !wasCancelled(error) { seasonError = errorText(error) }
        }
    }

    /// Each tab that shows it asks as it appears: read again if that was not just done, as I may have joined or picked since.
    func loadTour(refresh: Bool = false) async {
        guard refresh || tourReadAt < .now - 10 else { return }
        let before = tourReadAt
        tourReadAt = .now
        do {
            let (loaded, since) = try await Offline.read { try await Tour.load(userID: userID) }
            tour = loaded
            tourOffline = since
            tourError = nil
        } catch {
            tourReadAt = before
            if !wasCancelled(error) { tourError = errorText(error) }
        }
    }

    func loadLeagues(refresh: Bool = false) async {
        guard refresh || leagues == nil else { return }
        do {
            let (loaded, since) = try await Offline.read { try await League.mine(userID) }
            leagues = loaded
            leaguesOffline = since
            leaguesError = nil
        } catch {
            if !wasCancelled(error) { leaguesError = errorText(error) }
        }
    }

    /// Back in the app: what was already read may have moved. It stays on screen meanwhile.
    func refresh() async {
        let seasonOpened = season != nil || seasonError != nil, leaguesOpened = leagues != nil || leaguesError != nil, tourOpened = tour != nil || tourError != nil
        async let season: Void = seasonOpened ? loadSeason(refresh: true) : ()
        async let leagues: Void = leaguesOpened ? loadLeagues(refresh: true) : ()
        async let tour: Void = tourOpened ? loadTour(refresh: true) : ()
        _ = await (season, leagues, tour)
    }

    func league(_ id: UUID) -> League? { leagues?.first { $0.id == id } }
}

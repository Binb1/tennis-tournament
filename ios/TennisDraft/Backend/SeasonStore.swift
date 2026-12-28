import Foundation

/// The season ranking and my leagues, read once for the Season and Leagues tabs: they filter one another.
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
        let seasonOpened = season != nil || seasonError != nil, leaguesOpened = leagues != nil || leaguesError != nil
        async let season: Void = seasonOpened ? loadSeason(refresh: true) : ()
        async let leagues: Void = leaguesOpened ? loadLeagues(refresh: true) : ()
        _ = await (season, leagues)
    }

    func league(_ id: UUID) -> League? { leagues?.first { $0.id == id } }
}

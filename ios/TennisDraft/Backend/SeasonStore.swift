import Foundation

/// The season ranking and my leagues, read once for the Season and Leagues tabs: they filter one another.
@Observable
final class SeasonStore {
    let userID: UUID
    private(set) var season: SeasonData?
    private(set) var seasonError: String?
    private(set) var leagues: [League]?
    private(set) var leaguesError: String?

    init(userID: UUID) { self.userID = userID }

    /// Reads it unless it is already there (`refresh`: again, as after a pull down).
    func loadSeason(refresh: Bool = false) async {
        guard refresh || season == nil else { return }
        do {
            season = try await SeasonData.load()
            seasonError = nil
        } catch {
            if !wasCancelled(error) { seasonError = error.localizedDescription }
        }
    }

    func loadLeagues(refresh: Bool = false) async {
        guard refresh || leagues == nil else { return }
        do {
            leagues = try await League.mine(userID)
            leaguesError = nil
        } catch {
            if !wasCancelled(error) { leaguesError = error.localizedDescription }
        }
    }

    func league(_ id: UUID) -> League? { leagues?.first { $0.id == id } }
}

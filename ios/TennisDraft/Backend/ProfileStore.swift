import Foundation
import Supabase

/// What the Profile tab shows (src/pages/Profile.tsx): my socials, my place in each season, my tournaments and their points.
@Observable
final class ProfileStore {
    let userID: UUID
    private(set) var xHandle: String?
    private(set) var instagramHandle: String?
    /// Newest first. Seasons not started yet are left out.
    private(set) var seasons: [SeasonSummary] = []
    private(set) var list: TournamentList?
    /// Points of each of my tournaments, by tournament id.
    private(set) var points: [UUID: Int] = [:]
    private(set) var error: String?

    init(userID: UUID) { self.userID = userID }

    /// Shows what it had while it reads again.
    func load() async {
        do {
            async let handles: [Socials] = supabase.from("profiles").select("x_handle, instagram_handle").eq("id", value: userID).execute().value
            async let seasons = SeasonSummary.load(userID: userID)
            async let list = TournamentList.load(userID: userID)
            async let entryPoints: [EntryPoints] = fetchAll {
                supabase.from("season_entry_points").select("entry_id, points").eq("user_id", value: userID)
                    .order("entry_id").range(from: $0, to: $1)
            }
            let (handle, summaries, tournaments, rows) = try await (handles.first, seasons, list, entryPoints)
            xHandle = handle?.x_handle
            instagramHandle = handle?.instagram_handle
            self.seasons = summaries
            self.list = tournaments
            let byEntry = Dictionary(rows.map { ($0.entry_id, $0.points) }, uniquingKeysWith: { a, _ in a })
            points = tournaments.mine.reduce(into: [:]) { $0[$1.key] = byEntry[$1.value.entryID] }
            error = nil
        } catch {
            if !wasCancelled(error) { self.error = error.localizedDescription }
        }
    }

    /// Both handles are replaced, as on the website: an empty one removes it.
    func saveSocials(x: String?, instagram: String?) async throws {
        try await supabase.from("profiles").update(SocialsUpdate(x_handle: x, instagram_handle: instagram))
            .eq("id", value: userID).execute()
        xHandle = x
        instagramHandle = instagram
    }
}

private nonisolated struct Socials: Decodable, Sendable {
    let x_handle: String?
    let instagram_handle: String?
}

private nonisolated struct EntryPoints: Decodable, Sendable {
    let entry_id: UUID
    let points: Int
}

/// Nil handles are sent as null: the update clears them.
private nonisolated struct SocialsUpdate: Encodable, Sendable {
    let x_handle: String?
    let instagram_handle: String?

    enum CodingKeys: String, CodingKey { case x_handle, instagram_handle }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(x_handle, forKey: .x_handle)
        try container.encode(instagram_handle, forKey: .instagram_handle)
    }
}

// MARK: - Seasons

/// My place in one season: the ranking of everyone (src/lib/season.ts, views `season_standings`).
nonisolated struct SeasonSummary: Identifiable, Sendable {
    let season: Int
    let rank: Int
    let tied: Bool
    let players: Int
    let points: Int
    let roundsWon: Int
    let tournamentsWon: Int
    let tournamentsPlayed: Int
    let championsPredicted: Int
    var id: Int { season }

    /// Points, then tournaments played, tournaments won, rounds won: equal on all four is the same rank.
    struct Score: Equatable, Sendable {
        var points = 0, played = 0, won = 0, roundsWon = 0
        var key: [Int] { [points, played, won, roundsWon] }
    }

    /// Competition ranking: the rank is one more than the players ahead.
    static func rank(of mine: Score, among all: [Score]) -> (rank: Int, tied: Bool) {
        (1 + all.count { mine.key.lexicographicallyPrecedes($0.key) }, all.count { $0 == mine } > 1)
    }

    static func load(userID: UUID) async throws -> [SeasonSummary] {
        async let standings: [Standing] = fetchAll {
            supabase.from("season_standings")
                .select("season, user_id, points, rounds_won, tournaments_won, tournaments_played, champions_predicted")
                .order("season", ascending: false).order("user_id").range(from: $0, to: $1)
        }
        async let roster: [Account] = fetchAll {
            supabase.from("profiles").select("id").is("deleted_at", value: nil).order("id").range(from: $0, to: $1)
        }
        async let newest = newestSeason()
        let rows = try await standings
        var bySeason = Dictionary(grouping: rows, by: \.season)
        // The newest season lists every player with an account, at 0 until they score.
        if let newest = try await newest {
            let ranked = Set((bySeason[newest] ?? []).map(\.user_id))
            bySeason[newest, default: []] += try await roster.filter { !ranked.contains($0.id) }.map { Standing(season: newest, user_id: $0.id) }
        }
        return bySeason.keys.sorted(by: >).compactMap { season in
            let all = bySeason[season]!
            // Nobody has played it yet: no place to show.
            guard all.contains(where: { $0.tournaments_played > 0 }), let me = all.first(where: { $0.user_id == userID }) else { return nil }
            let place = rank(of: me.score, among: all.map(\.score))
            return SeasonSummary(
                season: season, rank: place.rank, tied: place.tied, players: all.count, points: me.points, roundsWon: me.rounds_won,
                tournamentsWon: me.tournaments_won, tournamentsPlayed: me.tournaments_played, championsPredicted: me.champions_predicted
            )
        }
    }

    /// The UTC year of the newest tournament on the calendar. Test and draft tournaments don't make a season.
    private static func newestSeason() async throws -> Int? {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let from = utc.date(from: DateComponents(year: utc.component(.year, from: .now)))!
        let rows: [Start] = try await supabase.from("tournaments").select("starts_at")
            .eq("test", value: false).neq("status", value: "draft").gte("starts_at", value: from).execute().value
        return rows.compactMap(\.starts_at).map { utc.component(.year, from: $0) }.max()
    }
}

private nonisolated struct Standing: Decodable, Sendable {
    let season: Int
    let user_id: UUID
    var points = 0, rounds_won = 0, tournaments_won = 0, tournaments_played = 0, champions_predicted = 0

    var score: SeasonSummary.Score {
        .init(points: points, played: tournaments_played, won: tournaments_won, roundsWon: rounds_won)
    }
}

private nonisolated struct Account: Decodable, Sendable { let id: UUID }
private nonisolated struct Start: Decodable, Sendable { let starts_at: Date? }

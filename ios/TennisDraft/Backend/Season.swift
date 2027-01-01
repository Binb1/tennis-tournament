import Foundation
import Supabase

/// Season ranking (src/lib/season.ts, views `season_standings`): a season is the calendar year of a tournament's start.

/// A row of `season_standings`: one player's season.
nonisolated struct SeasonRow: Codable, Hashable, Sendable, Identifiable {
    let season: Int
    let userID: UUID
    let username: String
    let deletedAt: String?
    let points: Int
    let roundsWon: Int
    let tournamentsWon: Int
    let tournamentsPlayed: Int
    let championsPredicted: Int
    /// What the points are made of: the rounds won, the tournaments won, the champions called.
    let roundPoints, winnerBonus, championBonus: Int

    var id: UUID { userID }
    var name: String { deletedAt == nil ? username : String(localized: .commonDeletedUser) }

    static let select = "season, user_id, username, deleted_at, points, rounds_won, tournaments_won, tournaments_played, champions_predicted, round_points, winner_bonus, champion_bonus"

    enum CodingKeys: String, CodingKey {
        case season, username, points
        case userID = "user_id"
        case deletedAt = "deleted_at"
        case roundsWon = "rounds_won"
        case tournamentsWon = "tournaments_won"
        case tournamentsPlayed = "tournaments_played"
        case championsPredicted = "champions_predicted"
        case roundPoints = "round_points"
        case winnerBonus = "winner_bonus"
        case championBonus = "champion_bonus"
    }

    /// Someone signed up who has not scored yet: listed at 0 until they do.
    init(season: Int, userID: UUID, username: String) {
        self.init(season: season, userID: userID, username: username, deletedAt: nil, points: 0, roundsWon: 0, tournamentsWon: 0, tournamentsPlayed: 0)
    }

    init(season: Int, userID: UUID, username: String, deletedAt: String?, points: Int, roundsWon: Int, tournamentsWon: Int, tournamentsPlayed: Int, championsPredicted: Int = 0, roundPoints: Int = 0, winnerBonus: Int = 0, championBonus: Int = 0) {
        self.season = season
        self.userID = userID
        self.username = username
        self.deletedAt = deletedAt
        self.points = points
        self.roundsWon = roundsWon
        self.tournamentsWon = tournamentsWon
        self.tournamentsPlayed = tournamentsPlayed
        self.championsPredicted = championsPredicted
        self.roundPoints = roundPoints
        self.winnerBonus = winnerBonus
        self.championBonus = championBonus
    }

    /// Equal on all four of these means the same rank.
    fileprivate var score: [Int] { [points, tournamentsPlayed, tournamentsWon, roundsWon] }
}

nonisolated struct Ranked: Hashable, Sendable, Identifiable {
    let row: SeasonRow
    let rank: Int
    let tied: Bool
    var id: UUID { row.userID }
}

/// Competition ranking: points, then tournaments played, tournaments won, rounds won; equal rows share a rank.
nonisolated func rankSeason(_ rows: [SeasonRow]) -> [Ranked] {
    let sorted = rows.sorted { a, b in
        if a.score != b.score { return b.score.lexicographicallyPrecedes(a.score) }
        return a.username.localizedCompare(b.username) == .orderedAscending
    }
    return zip(sorted, ranks(sorted) { $0.score == $1.score }).map { Ranked(row: $0, rank: $1.rank, tied: $1.tied) }
}

/// The ranks of a sorted list: equal neighbours share one, and the next one skips.
nonisolated func ranks<T>(_ sorted: [T], equal: (T, T) -> Bool) -> [(rank: Int, tied: Bool)] {
    var ranks: [Int] = []
    for i in sorted.indices { ranks.append(i > 0 && equal(sorted[i - 1], sorted[i]) ? ranks[i - 1] : i + 1) }
    let shared = Dictionary(grouping: ranks, by: { $0 }).mapValues(\.count)
    return ranks.map { ($0, shared[$0]! > 1) }
}

/// Every season's rows, and what the page says about the calendar.
nonisolated struct SeasonData: Sendable {
    let rows: [SeasonRow]
    /// The newest season on the calendar and its first tournament's start, or nil when none is scheduled.
    let latest: (season: Int, opensAt: Date)?
    /// The last points reset: only rounds locked after it count.
    let resetAt: Date?
    /// Newest first.
    let seasons: [Int]
    /// Everyone's ranking of each season, ranked once.
    let everyone: [Int: [Ranked]]

    init(rows: [SeasonRow], latest: (season: Int, opensAt: Date)?, resetAt: Date?) {
        self.rows = rows
        self.latest = latest
        self.resetAt = resetAt
        seasons = Set(rows.map(\.season)).sorted(by: >)
        everyone = Dictionary(grouping: rows, by: \.season).mapValues(rankSeason)
    }

    /// The newest season, or this year before anything is listed.
    var current: Int { seasons.first ?? Calendar.utc.component(.year, from: .now) }

    /// Before a season's first tournament starts nobody has played it: every row is a placeholder at 0.
    func isPreSeason(_ season: Int) -> Bool { !rows.contains { $0.season == season && $0.tournamentsPlayed > 0 } }

    /// A season's ranking among some players only (a league), or among everyone.
    func ranking(of season: Int, among members: Set<UUID>?) -> [Ranked] {
        guard let members else { return everyone[season] ?? [] }
        return rankSeason(rows.filter { $0.season == season && members.contains($0.userID) })
    }

    /// The newest season also lists every player with an account, at 0 points until they score: signing up is enough to appear in it.
    static func load() async throws -> SeasonData {
        async let standings: [SeasonRow] = fetchAll {
            supabase.from("season_standings").select(SeasonRow.select).order("season", ascending: false).order("user_id").range(from: $0, to: $1)
        }
        async let profiles: [Roster] = fetchAll {
            supabase.from("profiles").select("id, username").is("deleted_at", value: nil).order("id").range(from: $0, to: $1)
        }
        async let starts = latestSeason()
        // The reset only feeds a note: no note is better than no page.
        async let reset = lastReset()
        var rows = try await standings
        let latest = try await starts
        if let latest {
            let ranked = Set(rows.filter { $0.season == latest.season }.map(\.userID))
            rows += try await profiles.filter { !ranked.contains($0.id) }.map { SeasonRow(season: latest.season, userID: $0.id, username: $0.username) }
        }
        return SeasonData(rows: rows, latest: latest, resetAt: await reset)
    }

    /// Season = UTC year of the start. Test and draft tournaments don't make a season.
    private static func latestSeason() async throws -> (season: Int, opensAt: Date)? {
        let from = Calendar.utc.date(from: DateComponents(year: Calendar.utc.component(.year, from: .now)))!
        let rows: [Start] = try await supabase.from("tournaments").select("starts_at")
            .eq("test", value: false).neq("status", value: "draft").gte("starts_at", value: from).order("starts_at").execute().value
        let dates = rows.compactMap(\.startsAt)
        guard let newest = dates.map({ Calendar.utc.component(.year, from: $0) }).max() else { return nil }
        return (newest, dates.first { Calendar.utc.component(.year, from: $0) == newest }!)
    }

    static func lastReset() async -> Date? {
        let rows: [Reset]? = try? await supabase.from("season_resets").select("at").order("at", ascending: false).limit(1).execute().value
        return rows?.first?.at
    }
}

private nonisolated struct Roster: Decodable, Sendable {
    let id: UUID
    let username: String
}

private nonisolated struct Start: Decodable, Sendable {
    let startsAt: Date?
    enum CodingKeys: String, CodingKey { case startsAt = "starts_at" }
}

private nonisolated struct Reset: Decodable, Sendable {
    let at: Date
}

extension Calendar {
    /// Seasons are cut by the UTC year, as in the database.
    nonisolated static var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }
}

/// "1er", "2nd", "3.º": the rank with its suffix, by the language's own rule.
func rankOrdinal(_ rank: Int) -> String {
    let suffix: String
    switch Bundle.main.preferredLocalizations.first {
    case "fr": suffix = rank == 1 ? String(localized: .commonOrdOne) : String(localized: .commonOrdOther)
    case "es": suffix = String(localized: .commonOrdOther)
    default:
        switch (rank % 10, rank % 100) {
        case (_, 11...13): suffix = String(localized: .commonOrdOther)
        case (1, _): suffix = String(localized: .commonOrdOne)
        case (2, _): suffix = String(localized: .commonOrdTwo)
        case (3, _): suffix = String(localized: .commonOrdFew)
        default: suffix = String(localized: .commonOrdOther)
        }
    }
    return "\(rank)\(suffix)"
}

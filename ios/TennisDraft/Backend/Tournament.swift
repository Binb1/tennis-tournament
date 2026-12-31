import Foundation
import Supabase

// What the tournaments list and a tournament page read: same tables, views and RPCs as src/lib/supabase.ts.

nonisolated enum TournamentStatus: String, Codable, Sendable {
    case draft, registration, live, finished
}

nonisolated struct Count: Codable, Hashable, Sendable {
    let count: Int
}

/// A row of `tournaments`, with the embedded count of players.
nonisolated struct Tournament: Codable, Hashable, Identifiable, Sendable {
    let id: UUID
    let name: String
    let tour: String
    let drawSize: Int
    let status: TournamentStatus
    let startsAt: Date?
    /// The court painted on this tournament's page; nil is the player's own.
    let theme: String?
    /// People can join while live, as long as a round is still open.
    let lateJoin: Bool
    /// Admin-only test tournament: no season points.
    let test: Bool
    let category: Category
    let country: String?
    let players: [Count]

    static let select = "*, players(count)"

    enum CodingKeys: String, CodingKey {
        case id, name, tour, status, theme, test, category, country, players
        case drawSize = "draw_size"
        case startsAt = "starts_at"
        case lateJoin = "late_join"
    }

    /// Registration without an imported draw is shown as "draw coming soon".
    var hasDraw: Bool { (players.first?.count ?? 0) > 0 }
    var flag: String? { Flag.emoji(country) }

    var statusLabel: String {
        switch status {
        case .registration where !hasDraw: String(localized: .commonStatusNoDraw)
        case .registration: String(localized: .commonStatusRegistration)
        case .live: String(localized: .commonStatusLive)
        case .finished: String(localized: .commonStatusFinished)
        case .draft: String(localized: .commonStatusDraft)
        }
    }

    /// Joining: during registration, or while live with late sign-ups on and a round still open.
    func canJoin(rounds: [Round], now: Date) -> Bool {
        status == .registration || (status == .live && lateJoin && rounds.contains { $0.locksAt > now })
    }
}

nonisolated struct Round: Codable, Hashable, Identifiable, Sendable {
    let id: UUID
    let tournamentID: UUID
    let idx: Int
    let name: String
    let locksAt: Date

    enum CodingKeys: String, CodingKey {
        case id, idx, name
        case tournamentID = "tournament_id"
        case locksAt = "locks_at"
    }
}

/// A row of the view `entry_status`: one entry's standing.
nonisolated struct EntryStatus: Codable, Hashable, Sendable {
    let entryID: UUID
    let tournamentID: UUID
    let alive: Bool
    let eliminatedRound: Int?

    enum CodingKeys: String, CodingKey {
        case alive
        case entryID = "entry_id"
        case tournamentID = "tournament_id"
        case eliminatedRound = "eliminated_round"
    }
}

nonisolated struct PlayerResult: Decodable, Sendable {
    let playerID: UUID
    let roundID: UUID
    let result: String?

    enum CodingKeys: String, CodingKey {
        case result
        case playerID = "player_id"
        case roundID = "round_id"
    }
}

/// Fetches every row of a query past the API's 1,000-row cap, one page at a time.
func fetchAll<T: Decodable & Sendable>(_ query: (Int, Int) -> PostgrestTransformBuilder) async throws -> [T] {
    let size = 1000
    var rows: [T] = []
    while true {
        let page: [T] = try await query(rows.count, rows.count + size - 1).execute().value
        rows += page
        if page.count < size { return rows }
    }
}

/// A request that was only cancelled (the screen went away), not a failure to show.
func wasCancelled(_ error: Error) -> Bool {
    error is CancellationError || (error as? URLError)?.code == .cancelled
}

// MARK: - The list

/// My latest pick in an entry, with the player's result in that round.
nonisolated struct LastPick: Sendable {
    let roundID: UUID
    let roundIdx: Int
    let roundName: String
    let player: String
    let country: String?
    /// nil: not played yet.
    let result: String?
    /// Every round with a pick, queued ones included.
    let picked: Set<UUID>
}

/// Everything the tournaments list shows.
struct TournamentList {
    let tournaments: [Tournament]
    /// My entry in each tournament I joined, by tournament id.
    let mine: [UUID: EntryStatus]
    /// The first round not locked yet of each tournament being played, by tournament id.
    let openRound: [UUID: Round]
    /// By entry id.
    let lastPicks: [UUID: LastPick]
    /// False when the picks could not be read (no network, and no copy of them): the list then shows no pick names.
    var picksKnown = true

    static func load(userID: UUID) async throws -> TournamentList {
        async let all: [Tournament] = fetchAll {
            supabase.from("tournaments").select(Tournament.select)
                .order("starts_at", ascending: false).order("id").range(from: $0, to: $1)
        }
        async let status: [EntryStatus] = fetchAll {
            supabase.from("entry_status").select().eq("user_id", value: userID).order("entry_id").range(from: $0, to: $1)
        }
        let (tournaments, statuses) = try await (all, status)

        let playing = tournaments.filter { $0.status == .registration || $0.status == .live }.map(\.id)
        // The same request each time (no date in it), so an offline copy can answer it; the date is applied here.
        async let upcoming: [Round] = playing.isEmpty ? [] : fetchAll {
            supabase.from("rounds").select().in("tournament_id", values: playing)
                .order("tournament_id").order("idx").range(from: $0, to: $1)
        }
        async let picks = lastPicks(of: statuses)
        var open: [UUID: Round] = [:]
        let now = Date.now
        for round in try await upcoming where round.locksAt > now && open[round.tournamentID] == nil { open[round.tournamentID] = round }

        // Only the picks missing is no reason to hide the tournaments.
        var last: [UUID: LastPick]?
        do { last = try await picks } catch let error as URLError where error.code != .cancelled { last = nil }
        return TournamentList(
            tournaments: tournaments,
            mine: Dictionary(statuses.map { ($0.tournamentID, $0) }, uniquingKeysWith: { a, _ in a }),
            openRound: open,
            lastPicks: last ?? [:],
            picksKnown: last != nil
        )
    }

    /// The latest pick of each entry: the highest locked round (the result that counts), else the next open round
    /// with a pick. Picks queued after the round an entry was eliminated in are ignored.
    private static func lastPicks(of entries: [EntryStatus]) async throws -> [UUID: LastPick] {
        guard !entries.isEmpty else { return [:] }
        let outAt = Dictionary(entries.map { ($0.entryID, $0.eliminatedRound ?? .max) }, uniquingKeysWith: { a, _ in a })
        let rows: [PickRow] = try await fetchAll {
            supabase.from("picks")
                .select("entry_id, round_id, player_id, players(name, country), rounds(idx, name, locks_at)")
                .in("entry_id", values: outAt.keys.sorted { $0.uuidString < $1.uuidString }).order("entry_id").order("round_id").range(from: $0, to: $1)
        }
        let now = Date.now
        func locked(_ r: PickRow) -> Bool { r.rounds.map { $0.locksAt <= now } ?? false }
        func idx(_ r: PickRow) -> Int { r.rounds?.idx ?? 0 }
        func better(_ a: PickRow, _ b: PickRow) -> Bool {
            locked(a) != locked(b) ? locked(a) : locked(a) ? idx(a) > idx(b) : idx(a) < idx(b)
        }
        var last: [UUID: PickRow] = [:]
        var picked: [UUID: Set<UUID>] = [:]
        for row in rows where idx(row) <= outAt[row.entryID]! {
            picked[row.entryID, default: []].insert(row.roundID)
            if let current = last[row.entryID], !better(row, current) { continue }
            last[row.entryID] = row
        }
        guard !last.isEmpty else { return [:] }
        let results: [PlayerResult] = try await fetchAll {
            supabase.from("player_results").select("player_id, round_id, result")
                .in("round_id", values: Set(last.values.map(\.roundID)).sorted { $0.uuidString < $1.uuidString })
                .in("player_id", values: Set(last.values.map(\.playerID)).sorted { $0.uuidString < $1.uuidString })
                .order("player_id").order("round_id").range(from: $0, to: $1)
        }
        let result = Dictionary(results.map { ("\($0.playerID):\($0.roundID)", $0.result) }, uniquingKeysWith: { a, _ in a })
        return last.mapValues { row in
            LastPick(
                roundID: row.roundID, roundIdx: idx(row), roundName: row.rounds?.name ?? "",
                player: row.players?.name ?? "?", country: row.players?.country,
                result: result["\(row.playerID):\(row.roundID)"] ?? nil, picked: picked[row.entryID] ?? []
            )
        }
    }
}

private nonisolated struct PickRow: Decodable, Sendable {
    nonisolated struct Who: Decodable, Sendable { let name: String; let country: String? }
    nonisolated struct When: Decodable, Sendable { let idx: Int; let name: String; let locksAt: Date
        enum CodingKeys: String, CodingKey { case idx, name; case locksAt = "locks_at" }
    }
    let entryID: UUID
    let roundID: UUID
    let playerID: UUID
    let players: Who?
    let rounds: When?
    enum CodingKeys: String, CodingKey {
        case players, rounds
        case entryID = "entry_id"
        case roundID = "round_id"
        case playerID = "player_id"
    }
}

// MARK: - Words

/// True when the app is in French: the database's own messages and round names are in French.
private var inFrench: Bool { Bundle.main.preferredLocalizations.first == "fr" }

/// Round names are stored in French ("1er tour", "8es de finale", "Quarts"): shown as stored in French, translated
/// otherwise. An unknown name is shown as is.
func roundName(_ name: String) -> String {
    if inFrench { return name }
    let trimmed = name.trimmingCharacters(in: .whitespaces)
    if let n = trimmed.firstMatch(of: /^(\d+)\s*(?:er|e|ème)\s+tour$/.ignoresCase())?.1 { return String(localized: .roundNth(n: String(n))) }
    switch trimmed.lowercased() {
    case "8es de finale": return String(localized: .roundR16)
    case "quarts": return String(localized: .roundQf)
    case "demies": return String(localized: .roundSf)
    case "finale": return String(localized: .roundFinal)
    default: return name
    }
}

/// A round's name in a few characters ("T2", "1/4", "F").
func roundShort(_ name: String) -> String {
    let trimmed = name.trimmingCharacters(in: .whitespaces)
    if let n = trimmed.firstMatch(of: /^(\d+)\s*(?:er|e|ème)\s+tour$/.ignoresCase())?.1 { return String(localized: .roundShortNth(n: String(n))) }
    switch trimmed.lowercased() {
    case "8es de finale": return String(localized: .roundShortR16)
    case "quarts": return String(localized: .roundShortQf)
    case "demies": return String(localized: .roundShortSf)
    case "finale": return String(localized: .roundShortFinal)
    default: return name
    }
}

/// Time left: "2 d 5 h", "3 h 12 min", "12 min", or "12 min 05 s" under an hour with `seconds`.
func formatLeft(_ interval: TimeInterval, seconds: Bool = false) -> String {
    let s = max(0, Int(interval))
    let d = s / 86400, h = s % 86400 / 3600, m = s % 3600 / 60
    let text: String
    if d > 0 { text = String(localized: .timeDaysHours(d: String(d), h: String(h))) }
    else if h > 0 { text = String(localized: .timeHoursMinutes(h: String(h), m: String(m))) }
    else if seconds { text = String(localized: .timeMinutesSeconds(m: String(m), s: String(format: "%02d", s % 60))) }
    else { text = m > 0 ? String(localized: .timeMinutes(m: String(m))) : String(localized: .timeUnderMinute) }
    // Non-breaking spaces so a countdown never splits across lines.
    return text.replacingOccurrences(of: " ", with: "\u{00A0}")
}

/// The same in two parts, "17h" and "26min": the first one is written big.
func leftInTwo(_ interval: TimeInterval, seconds: Bool = false) -> (big: String, small: String) {
    let words = formatLeft(interval, seconds: seconds).split(separator: "\u{a0}").map(String.init)
    guard words.first?.first?.isNumber == true else { return ("0", "min") }
    // "17h 26min" in English, "17 h 26 min" in French.
    let second = words.dropFirst().firstIndex { $0.first?.isNumber == true } ?? words.count
    return (words[..<second].joined(separator: "\u{200a}"), words[second...].joined(separator: "\u{a0}"))
}

/// "4 January 2027" in the player's time zone, as the website does; "Date TBA" without one.
func formatDate(_ date: Date?) -> String {
    date?.formatted(.dateTime.day().month(.wide).year()) ?? String(localized: .commonDateTbd)
}

/// How far a day is, counted on the calendar in the player's time zone, as its date is shown: "today", "tomorrow", "in 4 days",
/// "in 3 weeks", "in 2 months". nil once it is past. The system has the words, in every language.
func whenWords(_ date: Date, now: Date, calendar: Calendar = .current, locale: Locale = .current) -> String? {
    let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)).day ?? 0
    guard days >= 0 else { return nil }
    let words = RelativeDateTimeFormatter()
    words.dateTimeStyle = .named
    words.locale = locale
    let far = if days < 21 { DateComponents(day: days) }
        else if days < 60 { DateComponents(weekOfMonth: Int((Double(days) / 7).rounded())) }
        else { DateComponents(month: Int((Double(days) / 30.4).rounded())) }
    return words.localizedString(from: far)
}

/// The time left to pick, its first part to write big: ("2", "days left"), ("5h", "12min left"), ("42", "min left").
func timeToPick(_ interval: TimeInterval) -> (big: String, small: String) {
    var (big, small) = leftInTwo(interval)
    if interval >= 2 * 86400, let days = DateComponentsFormatter.localizedString(from: DateComponents(day: Int(interval / 86400)), unitsStyle: .full) { (big, small) = (days, "") }
    if small.isEmpty {
        let number = big.prefix(while: \.isNumber)
        (big, small) = (String(number), big.dropFirst(number.count).trimmingCharacters(in: .whitespaces))
    }
    return (big, String(localized: .tournamentsLeftToPick(left: small)))
}

/// "Tuesday 29 December at 16:00", in the player's time zone.
func formatDateTime(_ date: Date) -> String {
    date.formatted(.dateTime.weekday(.wide).day().month(.wide).hour().minute())
}

/// "30 Dec, 14:00"; the day alone when the schedule has no time yet (midnight UTC).
func formatMatchTime(_ date: Date) -> String {
    (hasTime(date) ? date.formatted(.dateTime.day().month(.abbreviated).hour().minute()) : formatMatchDay(date))
        .replacing(" ", with: "\u{a0}") // one block, so a long line breaks before it
}

/// "30 Dec". Without a time the date is a day, not a moment: the same everywhere.
func formatMatchDay(_ date: Date) -> String {
    var day = Date.FormatStyle.dateTime.day().month(.abbreviated)
    if !hasTime(date) { day.timeZone = .gmt }
    return date.formatted(day)
}

/// "14:00"; nil when the schedule has no time yet.
func formatMatchHour(_ date: Date) -> String? { hasTime(date) ? date.formatted(.dateTime.hour().minute()) : nil }

private func hasTime(_ date: Date) -> Bool { date.timeIntervalSince1970.truncatingRemainder(dividingBy: 86400) != 0 }

/// An error as the player reads it: no network and a time-out in our own words (the system's are always in English).
func errorText(_ error: Error) -> String {
    switch (error as? URLError)?.code {
    case .notConnectedToInternet, .networkConnectionLost: String(localized: .errorsOffline)
    case .timedOut: String(localized: .errorsTimeout)
    default: error.localizedDescription
    }
}

/// The database raises its refusals in French; shown in the player's language, or as they come when unknown.
func dbError(_ message: String) -> String {
    if inFrench { return message }
    let known: [(String, LocalizedStringResource)] = [
        ("Ce joueur a déjà été choisi", .errorsPlayerUsed),
        ("Ce joueur a déclaré forfait", .errorsPlayerWithdrawn),
        ("Ce joueur est déjà éliminé", .errorsPlayerOut),
        ("Ce joueur est exempté de ce tour", .errorsPlayerBye),
        ("Ce joueur ne fait pas partie de ce tournoi", .errorsPlayerNotInTournament),
        ("Ce tour est verrouillé", .errorsRoundLocked),
        ("Choisissez un pseudo avant de rejoindre un tournoi", .errorsUsernameFirst),
        ("Choisissez un pseudo avant de rejoindre une ligue", .errorsLeagueUsernameFirst),
        ("Code de ligue inconnu", .errorsLeagueCode),
        ("Connexion requise", .errorsLoginRequired),
        ("Le nom de la ligue doit faire entre 2 et 40 caractères", .errorsLeagueName),
        ("Réservé au créateur de la ligue", .errorsLeagueOwnerOnly),
        ("Vous êtes déjà dans 3 ligues", .errorsLeagueLimit),
        ("Vous n'êtes pas dans cette ligue", .errorsLeagueNotMember),
        ("Le pronostic du vainqueur est fermé", .errorsChampionClosed),
        ("Les choix ne sont pas ouverts pour ce tournoi", .errorsPicksClosed),
        ("Les inscriptions sont fermées", .errorsJoinClosed),
        ("Les pronostics ne sont pas ouverts pour ce tournoi", .errorsChampionNotOpen),
        ("Tour introuvable", .errorsRoundNotFound),
        ("Tournoi introuvable", .errorsTournamentNotFound),
        ("Vous êtes déjà inscrit à ce tournoi", .errorsAlreadyJoined),
        ("Vous êtes éliminé de ce tournoi", .errorsEliminated),
        ("Vous n'êtes pas inscrit à ce tournoi", .errorsNotJoined),
    ]
    return known.first { message.hasPrefix($0.0) }.map { String(localized: $0.1) } ?? message
}

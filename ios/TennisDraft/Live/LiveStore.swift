import Foundation

/// The Live tab: the list of tournaments, then the page of each one being played, read as the tournament page reads it.
@Observable
final class LiveStore {
    let userID: UUID
    private(set) var list: TournamentList?
    /// One per tournament being played: mine first, then the next lock first.
    private(set) var pages: [TournamentStore] = []
    private(set) var error: String?
    private var listOffline: Date?
    private var readAt: Date?
    private var loading = false

    init(userID: UUID) { self.userID = userID }

    var offlineSince: Date? { ([listOffline] + pages.map(\.offlineSince)).compactMap { $0 }.min() }
    /// The first lock to come, in any of them.
    var nextLock: Date? { pages.compactMap(\.nextLock).min() }

    /// Going from one tab to another does not read everything again.
    func loadIfOld() async {
        if let readAt, readAt > .now - 60 { return }
        await load()
    }

    func load() async {
        guard !loading else { return }
        loading = true
        defer { loading = false }
        do {
            let (fresh, since) = try await Offline.read { [userID] in try await TournamentList.load(userID: userID) }
            let known = Dictionary(uniqueKeysWithValues: pages.map { ($0.tournament.id, $0) })
            let live = fresh.tournaments.filter(fresh.isLive).sorted { a, b in
                let mine = (fresh.mine[a.id] != nil, fresh.mine[b.id] != nil)
                return mine.0 != mine.1 ? mine.0 : (fresh.openRound[a.id]?.locksAt ?? .distantFuture) < (fresh.openRound[b.id]?.locksAt ?? .distantFuture)
            }
            pages = live.map { known[$0.id] ?? TournamentStore(tournament: $0, userID: userID) }
            list = fresh
            listOffline = since
            error = nil
            await withTaskGroup { group in
                for page in pages { group.addTask { await page.reload() } }
            }
            readAt = .now
        } catch {
            if !wasCancelled(error) { self.error = errorText(error) }
        }
    }

    /// A round locks while the tab is open: it closes at once, whatever the network does.
    func lockPassed() { pages.forEach { $0.lockPassed() } }
}

extension TournamentList {
    /// The server sets a tournament live a little after its first round locks.
    func isLive(_ tournament: Tournament) -> Bool {
        tournament.status == .live || tournament.status == .registration && tournament.hasDraw && openRound[tournament.id].map { $0.idx > 1 } == true
    }

    /// What is about to start: from 4 days before its first day on the calendar until it is live, mine first, then by start. One whose
    /// sign-ups are still open once it has begun stays; one left open by mistake does not.
    func startingSoon(now: Date, calendar: Calendar = .current) -> [Tournament] {
        let today = calendar.startOfDay(for: now)
        return tournaments.filter { tournament in
            guard !tournament.test, tournament.status == .registration, !isLive(tournament), let start = tournament.startsAt else { return false }
            return -14...4 ~= calendar.dateComponents([.day], from: today, to: calendar.startOfDay(for: start)).day ?? .max
        }
        .sorted { a, b in
            let mine = (mine[a.id] != nil, mine[b.id] != nil)
            return mine.0 != mine.1 ? mine.0 : (a.startsAt!, a.name) < (b.startsAt!, b.name)
        }
    }

    /// What comes next: my next tournament, else the next one, then the others that start on the same day.
    func next(after now: Date) -> [Tournament] {
        let coming = tournaments.filter { !$0.test && $0.status == .registration && !isLive($0) && $0.startsAt.flatMap { whenWords($0, now: now) } != nil }
            .sorted { ($0.startsAt!, $0.name) < ($1.startsAt!, $1.name) }
        guard let first = coming.first(where: { mine[$0.id] != nil }) ?? coming.first else { return [] }
        return [first] + coming.filter { $0.id != first.id && Calendar.current.isDate($0.startsAt!, inSameDayAs: first.startsAt!) }
    }
}

extension TournamentDetail {
    /// The matches being played and those of today, mine first, then by time. With none today, those of the next day of play.
    func matchesOfTheDay(now: Date) -> [BracketMatch] {
        let calendar = Calendar.current
        let drawn = bracket(withMyPicks: true).joined().filter { $0.match != nil && !$0.isBye }
        func day(_ date: Date) -> [BracketMatch] {
            drawn.filter { $0.match?.status == .live || $0.match?.scheduledAt.map { calendar.isDate($0, inSameDayAs: date) } == true }
        }
        var matches = day(now)
        if matches.isEmpty, let next = drawn.compactMap({ $0.match?.status == .scheduled ? $0.match?.scheduledAt : nil }).filter({ $0 > now }).min() {
            matches = day(next)
        }
        func order(_ match: BracketMatch) -> (Int, Date) {
            (match.isMine ? 0 : match.match?.status == .live ? 1 : match.match?.status == .scheduled ? 2 : 3, match.match?.scheduledAt ?? .distantFuture)
        }
        return matches.sorted { order($0) < order($1) }
    }
}

extension BracketMatch {
    var isMine: Bool { sides.contains(where: \.isMine) }
}

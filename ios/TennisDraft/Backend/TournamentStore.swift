import Foundation
import Supabase

/// One tournament's page: what it shows, and the picks saved from it. The page and its sheets share it, so all of them
/// show what the database holds: nothing changes on screen before a change is accepted and read back.
@Observable
final class TournamentStore {
    /// A change that did not go through, or only in part.
    struct Failure {
        let title: LocalizedStringResource
        let reason: String
        /// nil when the database refused: trying again would not help.
        let retry: (() async -> Bool)?
    }

    let userID: UUID
    private(set) var tournament: Tournament
    private(set) var detail: TournamentDetail?
    /// Why the page could not load.
    private(set) var error: String?
    /// When what the page shows comes from the offline copy: from when. nil when it was all read live.
    private(set) var offlineSince: Date?
    /// The time the rounds are judged by: moves at each load, and at each lock even when nothing can be loaded.
    private(set) var now = Date.now
    /// When the page was last read. The leaderboard is read and judged as of then.
    private(set) var readAt: Date?
    /// What is being saved: a player, or the round being cleared. One change at a time.
    private(set) var saving: UUID?
    var failure: Failure?
    /// Count of changes saved, and of changes that were not: the page answers each with a haptic.
    private(set) var saved = 0
    private(set) var refused = 0
    /// Set when a change may be in the database but the page could not read it back: until a live read succeeds, what the
    /// page shows is not current. The text is the line to show.
    private(set) var outdated: LocalizedStringResource?
    /// Set by a change made of several writes once the first went through: the rest failing no longer means "nothing sent".
    var stepped = false
    private var loads = 0
    private let loader: (UUID, UUID) async throws -> TournamentDetail

    /// `loader`: how the page is read; tests give their own.
    init(tournament: Tournament, userID: UUID, loader: @escaping (UUID, UUID) async throws -> TournamentDetail = TournamentDetail.load) {
        self.tournament = tournament
        self.userID = userID
        self.loader = loader
    }

    /// The first lock the page has not read past: once it is over, the page has to read the tournament again.
    var nextLock: Date? { readAt.flatMap { read in detail?.rounds.first { $0.locksAt > read }?.locksAt } }
    var openRounds: [Round] { detail?.openRounds(now: now) ?? [] }

    /// A round locks while the page is open: it closes at once, whatever the network does.
    func lockPassed() { now = .now }

    /// False when it could not load; the page then keeps what it had, with the error.
    @discardableResult func reload() async -> Bool {
        loads += 1
        let load = loads
        // Taken before the read: a round that locks meanwhile is not judged on an answer from before its lock.
        let start = Date.now
        do {
            let (fresh, since) = try await Offline.read { try await loader(tournament.id, userID) }
            // A slow, older answer never replaces a newer one.
            guard load == loads else { return true }
            detail = fresh
            offlineSince = since
            if since == nil { outdated = nil }
            tournament = fresh.tournament
            now = max(now, start) // a round that locked during the read stays closed
            readAt = start
            error = nil
            return true
        } catch {
            if load == loads, !wasCancelled(error) { self.error = errorText(error) }
            return false
        }
    }

    // MARK: Saving

    /// Picks a player, then removes the later picks he makes impossible: two steps, as on the website.
    @discardableResult func pick(_ player: Player, in round: Round) async -> Bool {
        guard let detail else { return false }
        let before = detail.pick(in: round)
        let removed = detail.choice(player, in: round, now: now).removed
        return await save(player.id, retry: { await self.pick(player, in: round) }) {
            try await TournamentDetail.makePick(player.id, in: round.id)
            self.stepped = true
            if before != player {
                Analytics.track(.pickMade(self.tournament, round, isChange: before != nil))
            }
            for pick in removed { try await TournamentDetail.clearPick(in: pick.round.id) }
        } check: { fresh in
            fresh.pick(in: round) != player ? .no
                : fresh.choice(player, in: round, now: self.now).removed.isEmpty ? .yes : .partly
        }
    }

    @discardableResult func clear(_ round: Round) async -> Bool {
        await save(round.id, retry: { await self.clear(round) }) {
            try await TournamentDetail.clearPick(in: round.id)
        } check: { $0.pick(in: round) == nil ? .yes : .no }
    }

    /// nil removes the prediction.
    @discardableResult func predict(_ player: Player?) async -> Bool {
        await save(player?.id ?? tournament.id, retry: { await self.predict(player) }) {
            try await TournamentDetail.setChampion(player?.id, in: self.tournament.id)
        } check: { $0.champion == player ? .yes : .no }
    }

    enum Saved { case yes, partly, no }

    /// Writes, reads the tournament back, and says what really happened: an answer can be lost after the database has
    /// accepted the change, and a second step can fail after the first.
    func save(
        _ id: UUID, retry: @escaping () async -> Bool, write: () async throws -> Void, check: (TournamentDetail) -> Saved
    ) async -> Bool {
        guard saving == nil else { return false }
        saving = id
        failure = nil
        defer { saving = nil }
        stepped = false
        // What the page shows is not current: read again first, and let the player choose on what is really there.
        if outdated != nil {
            if !(await Offline.live { await reload() }) {
                refused += 1
                failure = Failure(title: .pickNotRefreshed, reason: error ?? "", retry: { await self.reload() })
            }
            return false
        }
        var problem: Error?
        do { try await write() } catch { problem = error }
        // Without a network the change never left the phone: say so at once, there is nothing to read back.
        if let problem = problem as? URLError, problem.code == .notConnectedToInternet, !stepped {
            refused += 1
            failure = Failure(title: .pickNotSaved, reason: errorText(problem), retry: retry)
            return false
        }
        // The copies of picks are outdated now.
        Offline.forgetPicks()
        // What confirms a change is read live: an answer from the offline copy confirms nothing.
        let read = await Offline.live { await reload() }

        guard let problem else {
            saved += 1
            if !read {
                outdated = .pickNotRefreshed
                failure = Failure(title: .pickNotRefreshed, reason: error ?? "", retry: { await self.reload() })
            }
            return read
        }
        // Read back nothing, but a first write went through: the pick is in, the rest is not known.
        let outcome = read ? detail.map(check) ?? .no : stepped ? .partly : .no
        if outcome == .yes {
            saved += 1
            return true
        }
        refused += 1
        let refusal = (problem as? PostgrestError)?.message
        // The database refusing means nothing changed; an answer lost on the way means it may have.
        if !read, refusal == nil { outdated = .pickNotConfirmed }
        failure = Failure(
            title: outcome == .partly ? .pickPartlySaved : read || refusal != nil ? .pickNotSaved : .pickNotConfirmed,
            reason: refusal.map(dbError) ?? errorText(problem),
            retry: refusal == nil || outcome == .partly ? retry : nil
        )
        return false
    }
}

private extension TournamentDetail.Choice {
    var removed: [TournamentDetail.MyPick] {
        effects.compactMap { if case .removes(let pick) = $0 { pick } else { nil } }
    }
}

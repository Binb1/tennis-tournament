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
    /// The time the rounds are judged by: moves at each load, so at each lock.
    private(set) var now = Date.now
    /// What is being saved: a player, or the round being cleared. One change at a time.
    private(set) var saving: UUID?
    var failure: Failure?
    /// Count of changes saved, and of changes that were not: the page answers each with a haptic.
    private(set) var saved = 0
    private(set) var refused = 0
    private var loads = 0

    init(tournament: Tournament, userID: UUID) {
        self.tournament = tournament
        self.userID = userID
    }

    /// The next lock. When it passes, the page reads the tournament again.
    var nextLock: Date? { detail?.rounds.first { $0.locksAt > now }?.locksAt }
    var openRounds: [Round] { detail?.openRounds(now: now) ?? [] }

    /// False when it could not load; the page then keeps what it had, with the error.
    @discardableResult func reload() async -> Bool {
        loads += 1
        let load = loads
        do {
            let (fresh, since) = try await Offline.read { try await TournamentDetail.load(id: tournament.id, userID: userID) }
            // A slow, older answer never replaces a newer one.
            guard load == loads else { return true }
            detail = fresh
            offlineSince = since
            tournament = fresh.tournament
            now = .now
            error = nil
            return true
        } catch {
            if load == loads, !wasCancelled(error) { self.error = error.localizedDescription }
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

    private enum Saved { case yes, partly, no }

    /// Writes, reads the tournament back, and says what really happened: an answer can be lost after the database has
    /// accepted the change, and a second step can fail after the first.
    private func save(
        _ id: UUID, retry: @escaping () async -> Bool, write: () async throws -> Void, check: (TournamentDetail) -> Saved
    ) async -> Bool {
        guard saving == nil else { return false }
        saving = id
        failure = nil
        defer { saving = nil }
        var problem: Error?
        do { try await write() } catch { problem = error }
        // The copies of picks are outdated now (unless the change never left the phone).
        if (problem as? URLError)?.code != .notConnectedToInternet { Offline.forgetPicks() }
        // What confirms a change is read live: an answer from the offline copy confirms nothing.
        let read = await Offline.live { await reload() }

        guard let problem else {
            saved += 1
            if !read { failure = Failure(title: .pickNotRefreshed, reason: error ?? "", retry: { await self.reload() }) }
            return read
        }
        let outcome = read ? detail.map(check) ?? .no : .no
        if outcome == .yes {
            saved += 1
            return true
        }
        refused += 1
        let refusal = (problem as? PostgrestError)?.message
        // Without a network the change never left the phone.
        let notSent = (problem as? URLError)?.code == .notConnectedToInternet
        failure = Failure(
            title: outcome == .partly ? .pickPartlySaved : read || refusal != nil || notSent ? .pickNotSaved : .pickNotConfirmed,
            reason: refusal.map(dbError) ?? problem.localizedDescription,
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

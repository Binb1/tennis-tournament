import Foundation
import Testing
@testable import TennisDraft

/// A round that locks while the page is open (Backend/TournamentStore.swift).
@MainActor struct TournamentStoreTests {
    private func page(locksIn seconds: TimeInterval) -> TournamentDetail {
        let id = UUID()
        return TournamentDetail(
            tournament: Tournament(
                id: id, name: "Test", tour: "ATP", drawSize: 8, status: .live, startsAt: .now, theme: nil,
                lateJoin: true, test: true, category: .atp250, country: nil, players: []
            ),
            rounds: [Round(id: UUID(), tournamentID: id, idx: 1, name: "Finale", locksAt: .now + seconds)],
            players: [], results: [], matches: [],
            me: .init(entryID: UUID(), status: nil, picks: [:], waived: [], champion: nil)
        )
    }

    @Test func aRoundClosesAtItsLockEvenWithoutANetwork() async throws {
        let detail = page(locksIn: 0.2)
        var reachable = true
        let store = TournamentStore(tournament: detail.tournament, userID: UUID()) { _, _ in
            if reachable { return detail }
            throw URLError(.notConnectedToInternet)
        }
        await store.reload()
        #expect(store.openRounds.count == 1)
        reachable = false
        try await Task.sleep(for: .seconds(0.3))
        store.lockPassed()
        await store.reload()
        #expect(store.openRounds.isEmpty && store.error != nil)
        #expect(store.nextLock != nil) // still to be read past
        reachable = true
        await store.reload()
        #expect(store.nextLock == nil)
    }

    @Test func aRoundThatLocksDuringAReadIsReadAgain() async {
        let detail = page(locksIn: 0.2)
        let store = TournamentStore(tournament: detail.tournament, userID: UUID()) { _, _ in
            try await Task.sleep(for: .seconds(0.3))
            return detail
        }
        await store.reload()
        #expect(store.nextLock != nil) // the lock is still to come for the page, which then reads again
    }
}

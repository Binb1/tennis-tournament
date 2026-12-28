import Foundation
import Testing
@testable import TennisDraft

/// The ranking (Backend/Leaderboard.swift): equal standings share a rank, the next rank skips, a league recounts.
@MainActor struct LeaderboardTests {
    private func entry(_ name: String, alive: Bool, survived: Int, user: UUID = UUID()) -> Leaderboard.Entry {
        Leaderboard.Entry(
            id: UUID(), userID: user, name: name, alive: alive, survived: survived, eliminatedRound: alive ? nil : survived + 1,
            picks: [:], waived: [], champion: nil
        )
    }

    @Test func equalStandingsShareARank() {
        let board = Leaderboard(entries: [
            entry("a", alive: true, survived: 2), entry("b", alive: true, survived: 2),
            entry("c", alive: false, survived: 2), entry("d", alive: false, survived: 1),
        ], leagues: [])
        let ranked = board.ranking(in: nil)
        #expect(ranked.map(\.rank) == [1, 1, 3, 4])
        #expect(ranked.map(\.tied) == [true, true, false, false])
    }

    @Test func aLeagueCountsRanksAgain() {
        let friend = UUID()
        let board = Leaderboard(entries: [entry("a", alive: true, survived: 2), entry("b", alive: false, survived: 1, user: friend)], leagues: [])
        let league = Leaderboard.League(id: UUID(), name: "x", members: [friend])
        #expect(board.ranking(in: league).map(\.rank) == [1])
    }
}

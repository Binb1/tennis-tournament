import Foundation
import Testing
@testable import TennisDraft

/// Blocked players are kept on the phone and hide a name everywhere; the season place is the ranking of everyone.
@MainActor struct ProfileTests {
    @Test func blockedPlayersStayBlockedAfterARelaunch() throws {
        let defaults = try #require(UserDefaults(suiteName: "ProfileTests-\(UUID())"))
        let id = UUID()
        let first = BlockedPlayers(defaults: defaults)
        #expect(first.name(of: id, "Ann") == "Ann")
        first.block(id, name: "Ann")
        let relaunched = BlockedPlayers(defaults: defaults)
        #expect(relaunched.name(of: id, "Ann") != "Ann")
        #expect(relaunched.name(of: UUID(), "Bob") == "Bob")
        relaunched.unblock(id.uuidString)
        #expect(BlockedPlayers(defaults: defaults).name(of: id, "Ann") == "Ann")
    }

    @Test func equalSeasonsShareARank() {
        func score(_ points: Int, played: Int = 1) -> SeasonSummary.Score { .init(points: points, played: played) }
        let all = [score(30), score(20), score(20), score(10), score(20, played: 2)]
        let tied = SeasonSummary.rank(of: score(20), among: all)
        #expect(tied.rank == 3 && tied.tied)
        #expect(SeasonSummary.rank(of: score(20, played: 2), among: all).rank == 2)
        #expect(SeasonSummary.rank(of: score(10), among: all) == (5, false))
    }
}

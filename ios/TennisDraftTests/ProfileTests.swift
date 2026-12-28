import Foundation
import Testing
@testable import TennisDraft

/// Blocked players are kept on the phone and hide a name everywhere.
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
}

import Foundation
import Testing
@testable import TennisDraft

/// Reading offline (Backend/Offline.swift), with a fake network: a copy is served only when the network fails, never
/// for what confirms a change, and a screen is told when any of its content came from it.
@Suite(.serialized) struct OfflineTests {
    /// Answers every read, except those of the paths in `down`, which fail as without a network.
    final class FakeNetwork: URLProtocol, @unchecked Sendable {
        nonisolated(unsafe) static var down: Set<String> = []
        nonisolated(unsafe) static var sent = 0

        override class func canInit(with request: URLRequest) -> Bool { true }
        override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

        override func startLoading() {
            let url = request.url!
            Self.sent += 1
            if Self.down.contains(url.lastPathComponent) {
                client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
                return
            }
            let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": "application/json"])!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data("[\"\(url.lastPathComponent)\"]".utf8))
            client?.urlProtocolDidFinishLoading(self)
        }

        override func stopLoading() {}
    }

    init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [FakeNetwork.self]
        Offline.network = URLSession(configuration: configuration)
        FakeNetwork.down = []
        FakeNetwork.sent = 0
        Offline.isSignedIn = { false }
        Offline.clear()
    }

    /// A read as the client sends it: with my token, or with the public key alone (when the token cannot be refreshed).
    private func get(_ table: String, token: String?) async throws -> String {
        var request = URLRequest(url: URL(string: "https://test.example/rest/v1/\(table)")!)
        request.setValue("Bearer \(token ?? Offline.publicKey)", forHTTPHeaderField: "Authorization")
        let (data, _) = try await Offline.session.data(for: request)
        return String(decoding: data, as: UTF8.self)
    }

    @Test func aSignedInReadWithoutMyTokenIsNotSentNorStored() async throws {
        Offline.isSignedIn = { true }
        let mine = try await get("picks", token: "my-token")
        let sent = FakeNetwork.sent
        // The token cannot be refreshed: nothing is sent, and the copy of my picks answers.
        let result = try await Offline.read { try await get("picks", token: nil) }
        #expect(FakeNetwork.sent == sent && result.value == mine && result.since != nil)
        // Without a copy it is an error, never a visitor's answer.
        await #expect(throws: URLError.self) { try await get("players", token: nil) }
        #expect(FakeNetwork.sent == sent)
        FakeNetwork.down = ["players"]
        await #expect(throws: URLError.self) { try await get("players", token: nil) } // and nothing was stored
    }

    @Test func aSignedOutReadWithThePublicKeyIsSent() async throws {
        _ = try await get("players", token: nil)
        #expect(FakeNetwork.sent == 1)
    }

    private func get(_ table: String) async throws -> String {
        let (data, _) = try await Offline.session.data(from: URL(string: "https://test.example/rest/v1/\(table)")!)
        return String(decoding: data, as: UTF8.self)
    }

    @Test func aCopyAnswersOnlyWhenTheNetworkFails() async throws {
        let live = try await Offline.read { try await get("picks") }
        #expect(live.since == nil)
        FakeNetwork.down = ["picks"]
        let offline = try await Offline.read { try await get("picks") }
        #expect(offline.value == live.value)
        #expect(offline.since != nil)
    }

    @Test func aScreenIsOfflineWhileAnyPartOfItIs() async throws {
        _ = try await Offline.read { (try await get("picks"), try await get("players")) }
        FakeNetwork.down = ["picks"]
        // The picks come from the copy, the players live: the screen is still told.
        let mixed = try await Offline.read { (try await get("picks"), try await get("players")) }
        #expect(mixed.since != nil)
        // Another screen's live read does not change it, and a full live read of this one clears it.
        FakeNetwork.down = []
        let other = try await Offline.read { try await get("players") }
        #expect(other.since == nil)
        let again = try await Offline.read { (try await get("picks"), try await get("players")) }
        #expect(again.since == nil)
    }

    @Test func whatConfirmsAChangeIsNeverTheCopy() async throws {
        _ = try await get("picks")
        FakeNetwork.down = ["picks"]
        await #expect(throws: URLError.self) { try await Offline.live { try await get("picks") } }
    }

    @Test func aChangedPickLeavesNoOldCopy() async throws {
        _ = try await get("picks")
        _ = try await get("players")
        Offline.forgetPicks()
        FakeNetwork.down = ["picks", "players"]
        await #expect(throws: URLError.self) { try await get("picks") }
        #expect(try await get("players").contains("players")) // the other copies stay
    }

    @Test func signingOutEmptiesTheCopy() async throws {
        _ = try await get("players")
        Offline.clear()
        FakeNetwork.down = ["players"]
        await #expect(throws: URLError.self) { try await get("players") }
    }

    // MARK: The page after a change

    @MainActor private func page() -> TournamentDetail {
        TournamentDetail(
            tournament: Tournament(
                id: UUID(), name: "Test", tour: "ATP", drawSize: 8, status: .live, startsAt: .now, theme: nil,
                lateJoin: true, test: true, category: .atp250, country: nil, entries: [], players: []
            ),
            rounds: [], players: [], results: [], matches: [], me: nil
        )
    }

    @MainActor @Test func aSavedChangeThatCannotBeReadBackLeavesThePageOutdatedUntilAReadSucceeds() async {
        let detail = page()
        var reachable = true
        var writes = 0
        let store = TournamentStore(tournament: detail.tournament, userID: UUID()) { _, _ in
            if reachable { return detail }
            throw URLError(.timedOut)
        }
        await store.reload()
        #expect(store.outdated == nil)

        // The write goes through, the read back fails: the page says it is out of date.
        reachable = false
        let saved = await store.save(UUID(), retry: { false }, write: { writes += 1 }, check: { _ in .yes })
        #expect(!saved && writes == 1)
        #expect(store.outdated != nil)

        // A new change is not made on what is outdated: the page reads again first.
        let blocked = await store.save(UUID(), retry: { false }, write: { writes += 1 }, check: { _ in .yes })
        #expect(!blocked && writes == 1 && store.outdated != nil)

        // Once a live read succeeds, the page is current and changes go through again.
        reachable = true
        #expect(await store.reload())
        #expect(store.outdated == nil)
        #expect(await store.save(UUID(), retry: { false }, write: { writes += 1 }, check: { _ in .yes }))
        #expect(writes == 2)
    }

    @MainActor @Test func aChangeThatNeverLeftThePhoneIsSaidAtOnce() async {
        let detail = page()
        var reads = 0
        let store = TournamentStore(tournament: detail.tournament, userID: UUID()) { _, _ in reads += 1; return detail }
        await store.reload()
        let saved = await store.save(UUID(), retry: { false }, write: { throw URLError(.notConnectedToInternet) }, check: { _ in .yes })
        #expect(!saved && reads == 1 && store.failure != nil && store.outdated == nil)
    }

    @MainActor @Test func aSecondWriteLostWithoutNetworkNeverSaysNotSaved() async {
        let detail = page()
        var reachable = true
        let store = TournamentStore(tournament: detail.tournament, userID: UUID()) { _, _ in
            if reachable { return detail }
            throw URLError(.notConnectedToInternet)
        }
        await store.reload()
        // The first write went through, the network drops before the second: the pick is in.
        let saved = await store.save(UUID(), retry: { false }, write: {
            store.stepped = true
            reachable = false
            throw URLError(.notConnectedToInternet)
        }, check: { _ in .yes })
        #expect(!saved && store.outdated != nil)
        #expect(String(localized: store.failure?.title ?? .pickNotSaved) != String(localized: .pickNotSaved))
    }
}

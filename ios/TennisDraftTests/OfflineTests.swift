import Foundation
import Testing
@testable import TennisDraft

/// Reading offline (Backend/Offline.swift), with a fake network: a copy is served only when the network fails, never
/// for what confirms a change, and a screen is told when any of its content came from it.
@Suite(.serialized) struct OfflineTests {
    /// Answers every read, except those of the paths in `down`, which fail as without a network.
    final class FakeNetwork: URLProtocol, @unchecked Sendable {
        nonisolated(unsafe) static var down: Set<String> = []

        override class func canInit(with request: URLRequest) -> Bool { true }
        override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

        override func startLoading() {
            let url = request.url!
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
        Offline.clear()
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
}

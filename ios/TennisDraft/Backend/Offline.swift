import CryptoKit
import Foundation
import SwiftUI

/// Reading without a network. The database's answers to reads (GET /rest/v1) are kept as they come in; when the
/// network fails, the last one is served again, and the screen that asked is told from when its content is
/// (`Offline.read`). Writes and sign-in never go through it.
///
/// (A plain URLCache is not enough: the API sends no cache headers, so URLCache neither stores nor serves its answers.)
nonisolated enum Offline {
    /// The network behind the copy. Tests replace it.
    nonisolated(unsafe) static var network = URLSession(configuration: .ephemeral)

    /// Whether a player is signed in on this phone, and the public key that stands for "nobody" in the Authorization
    /// header: when the token cannot be refreshed, the client sends a read with the public key alone, and the database
    /// answers it as it would answer a visitor (no picks of mine). That answer is not a read of this player's data.
    nonisolated(unsafe) static var isSignedIn: () -> Bool = { supabase.auth.currentUser != nil }
    nonisolated(unsafe) static var publicKey = Backend.supabaseKey

    /// The URL session of the Supabase client.
    static let session: URLSession = {
        let configuration = URLSessionConfiguration.default
        configuration.protocolClasses = [ReadProtocol.self] + (configuration.protocolClasses ?? [])
        return URLSession(configuration: configuration)
    }()

    // MARK: What a screen shows

    /// Runs the reads of one screen, and says from when its content is: nil when all of it was read live, else the
    /// date of the oldest answer that came from the copy. Another screen's reads do not change it.
    static func read<T>(_ work: () async throws -> T) async throws -> (value: T, since: Date?) {
        let start = state.mark()
        let value = try await work()
        return (value, state.oldestServed(since: start))
    }

    /// Runs reads that must be live: the copy is not used, so without a network they fail. For what confirms a change.
    static func live<T>(_ work: () async throws -> T) async rethrows -> T {
        state.withLock { $0.live += 1 }
        defer { state.withLock { $0.live -= 1 } }
        return try await work()
    }

    // MARK: The copy

    /// On sign-out and account deletion: nothing of this player stays on the device. A read still in flight does not
    /// write into the emptied copy.
    static func clear() {
        state.withLock { $0.generation += 1 }
        try? FileManager.default.removeItem(at: directory)
    }

    /// After a change of a pick: the copies of picks are outdated, going offline must not show the previous one.
    static func forgetPicks() {
        let tables = ["picks-", "champion_picks-", "entries-"] // my entry is read along with its picks
        for name in (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? [] where tables.contains(where: name.hasPrefix) {
            try? FileManager.default.removeItem(at: directory.appending(path: name))
        }
    }

    private static let directory = URL.cachesDirectory.appending(path: "OfflineReads")

    private struct Copy: Codable {
        let date: Date
        let headers: [String: String]
        let body: Data
    }

    /// "picks-3f2a…": the table first, so a table can be dropped.
    private static func file(_ url: URL) -> URL {
        let table = url.pathComponents.dropFirst(3).first ?? "other"
        let hash = SHA256.hash(data: Data(url.absoluteString.utf8)).prefix(12).map { String(format: "%02x", $0) }.joined()
        return directory.appending(path: "\(table)-\(hash)")
    }

    fileprivate static func save(_ response: HTTPURLResponse, _ body: Data, of url: URL, generation: Int) {
        guard state.withLock({ $0.generation == generation }) else { return }
        let headers = ["Content-Type", "Content-Range"].reduce(into: [String: String]()) { $0[$1] = response.value(forHTTPHeaderField: $1) }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? JSONEncoder().encode(Copy(date: .now, headers: headers, body: body)).write(to: file(url))
    }

    /// The last answer to this read, if there is one and the screen may use it.
    fileprivate static func copy(of url: URL) -> (response: HTTPURLResponse, body: Data)? {
        guard state.withLock({ $0.live == 0 }), let data = try? Data(contentsOf: file(url)),
              let copy = try? JSONDecoder().decode(Copy.self, from: data),
              let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: copy.headers)
        else { return nil }
        state.withLock {
            $0.serves.append((id: $0.counter, date: copy.date))
            $0.serves = Array($0.serves.suffix(200))
        }
        return (response, copy.body)
    }

    fileprivate static var generation: Int { state.withLock { $0.generation } }

    // MARK: State

    private struct State {
        var generation = 0
        var live = 0
        var counter = 0
        var serves: [(id: Int, date: Date)] = []
    }

    private final class Box: @unchecked Sendable {
        private let lock = NSLock()
        private var value = State()

        func withLock<R>(_ body: (inout State) -> R) -> R {
            lock.lock()
            defer { lock.unlock() }
            return body(&value)
        }

        func mark() -> Int { withLock { $0.counter += 1; return $0.counter } }
        func oldestServed(since start: Int) -> Date? { withLock { $0.serves.filter { $0.id >= start }.map(\.date).min() } }
    }

    private static let state = Box()
}

private nonisolated final class ReadProtocol: URLProtocol, @unchecked Sendable {
    private var loading: Task<Void, Never>?

    override class func canInit(with request: URLRequest) -> Bool {
        request.httpMethod == "GET" && request.url?.path.hasPrefix("/rest/v1/") == true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url else { return }
        let request = request, generation = Offline.generation
        loading = Task {
            do {
                // Signed in, but the request carries no token of mine: nothing is sent, as without a network.
                if request.value(forHTTPHeaderField: "Authorization") == "Bearer \(Offline.publicKey)", Offline.isSignedIn() {
                    throw URLError(.notConnectedToInternet)
                }
                let (data, response) = try await Offline.network.data(for: request)
                if let response = response as? HTTPURLResponse, response.statusCode == 200 {
                    Offline.save(response, data, of: url, generation: generation)
                }
                finish(response, data)
            } catch let error as URLError where error.code != .cancelled {
                guard let copy = Offline.copy(of: url) else { return client?.urlProtocol(self, didFailWithError: error) ?? () }
                finish(copy.response, copy.body)
            } catch {
                client?.urlProtocol(self, didFailWithError: error)
            }
        }
    }

    override func stopLoading() { loading?.cancel() }

    private func finish(_ response: URLResponse, _ data: Data) {
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }
}

/// One discreet line at the top of a screen showing a copy: that it is offline, and from when.
struct OfflineNote: View {
    let since: Date?

    var body: some View {
        if let since {
            Section {
                Text(.shellOffline(date: since.formatted(date: .abbreviated, time: .shortened)))
                    .font(.footnote)
                    .foregroundStyle(.quiet)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4))
            }
        }
    }
}

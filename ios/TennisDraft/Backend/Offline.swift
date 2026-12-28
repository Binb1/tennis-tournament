import Foundation
import SwiftUI

/// Reading without a network. The database's answers to reads (GET /rest/v1) are kept as they come in; when the
/// network fails, the last one is served again and `Offline.since` says from when it is. Writes and sign-in never go
/// through it: a pick is never shown as saved when it is not.
///
/// (A plain URLCache is not enough: the API sends no cache headers, so URLCache neither stores nor serves its answers.)
@MainActor @Observable
final class Offline {
    static let shared = Offline()

    /// The date of the oldest answer served from the copy; nil while everything is read live.
    private(set) var since: Date?

    func served(_ date: Date) { since = min(since ?? date, date) }
    func live() { since = nil }

    /// On sign-out and account deletion: nothing of this player stays on the device.
    static func clear() {
        OfflineReads.cache.removeAllCachedResponses()
        Offline.shared.live()
    }
}

/// The URL session of the Supabase client.
nonisolated enum OfflineReads {
    /// Stored under the bare URL: the sign-in token, sent in a header, is never kept.
    static let cache = URLCache(memoryCapacity: 0, diskCapacity: 50_000_000, directory: nil)

    static let session: URLSession = {
        let configuration = URLSessionConfiguration.default
        configuration.protocolClasses = [ReadProtocol.self] + (configuration.protocolClasses ?? [])
        return URLSession(configuration: configuration)
    }()
}

private nonisolated final class ReadProtocol: URLProtocol, @unchecked Sendable {
    private static let network = URLSession(configuration: .ephemeral)
    private var loading: Task<Void, Never>?

    override class func canInit(with request: URLRequest) -> Bool {
        request.httpMethod == "GET" && request.url?.path.hasPrefix("/rest/v1/") == true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url else { return }
        let key = URLRequest(url: url)
        let request = request
        loading = Task {
            do {
                let (data, response) = try await Self.network.data(for: request)
                if (response as? HTTPURLResponse)?.statusCode == 200 {
                    OfflineReads.cache.storeCachedResponse(
                        CachedURLResponse(response: response, data: data, userInfo: ["date": Date.now], storagePolicy: .allowed), for: key
                    )
                    await Offline.shared.live()
                }
                finish(response, data)
            } catch let error as URLError where error.code != .cancelled {
                guard let copy = OfflineReads.cache.cachedResponse(for: key), let date = copy.userInfo?["date"] as? Date else {
                    return client?.urlProtocol(self, didFailWithError: error) ?? ()
                }
                await Offline.shared.served(date)
                finish(copy.response, copy.data)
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
    var body: some View {
        if let since = Offline.shared.since {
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

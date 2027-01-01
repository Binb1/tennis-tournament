import Foundation

/// A link of the website that the app opens itself: an invitation to a league, or a tournament's page.
nonisolated enum WebLink: Equatable {
    case invite(code: String)
    case tournament(UUID)

    /// nil for any other address.
    init?(_ url: URL) {
        let path = url.pathComponents // "/", "rejoindre", "ABC234"
        guard url.host() == Backend.website.host(), path.count == 3 else { return nil }
        switch path[1] {
        case "rejoindre": self = .invite(code: path[2].uppercased())
        case "tournois":
            guard let id = UUID(uuidString: path[2]) else { return nil }
            self = .tournament(id)
        default: return nil
        }
    }

    static func url(tournament id: UUID) -> URL { Backend.website.appending(path: "tournois/\(id.uuidString.lowercased())") }

    /// Where the last link opened is kept until its screen can show it: a signed-out player signs in first.
    static let pendingKey = "pending-link"
}

import Foundation

/// A row of `profiles` (public).
nonisolated struct Profile: Codable, Equatable {
    let id: UUID
    let username: String
    let isAdmin: Bool
    let deletedAt: String?

    enum CodingKeys: String, CodingKey {
        case id, username
        case isAdmin = "is_admin"
        case deletedAt = "deleted_at"
    }
}

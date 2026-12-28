import Foundation
import Supabase

/// What the Profile tab shows (src/pages/Profile.tsx): my socials, my tournaments and their points. The seasons come from the `SeasonStore`.
@Observable
final class ProfileStore {
    let userID: UUID
    private(set) var xHandle: String?
    private(set) var instagramHandle: String?
    private(set) var list: TournamentList?
    /// Points of each of my tournaments, by tournament id.
    private(set) var points: [UUID: Int] = [:]
    private(set) var error: String?
    /// When what the profile shows comes from the offline copy: from when.
    private(set) var offlineSince: Date?

    init(userID: UUID) { self.userID = userID }

    /// Shows what it had while it reads again.
    func load() async {
        do {
            let ((handle, tournaments, rows), since) = try await Offline.read {
                async let handles: [Socials] = supabase.from("profiles").select("x_handle, instagram_handle").eq("id", value: userID).execute().value
                async let list = TournamentList.load(userID: userID)
                async let entryPoints: [EntryPoints] = fetchAll {
                    supabase.from("season_entry_points").select("entry_id, points").eq("user_id", value: userID)
                        .order("entry_id").range(from: $0, to: $1)
                }
                return try await (handles.first, list, entryPoints)
            }
            offlineSince = since
            xHandle = handle?.x_handle
            instagramHandle = handle?.instagram_handle
            self.list = tournaments
            let byEntry = Dictionary(rows.map { ($0.entry_id, $0.points) }, uniquingKeysWith: { a, _ in a })
            points = tournaments.mine.reduce(into: [:]) { $0[$1.key] = byEntry[$1.value.entryID] }
            error = nil
        } catch {
            if !wasCancelled(error) { self.error = error.localizedDescription }
        }
    }

    /// Both handles are replaced, as on the website: an empty one removes it.
    func saveSocials(x: String?, instagram: String?) async throws {
        try await supabase.from("profiles").update(SocialsUpdate(x_handle: x, instagram_handle: instagram))
            .eq("id", value: userID).execute()
        xHandle = x
        instagramHandle = instagram
    }
}

private nonisolated struct Socials: Decodable, Sendable {
    let x_handle: String?
    let instagram_handle: String?
}

private nonisolated struct EntryPoints: Decodable, Sendable {
    let entry_id: UUID
    let points: Int
}

/// Nil handles are sent as null: the update clears them.
private nonisolated struct SocialsUpdate: Encodable, Sendable {
    let x_handle: String?
    let instagram_handle: String?

    enum CodingKeys: String, CodingKey { case x_handle, instagram_handle }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(x_handle, forKey: .x_handle)
        try container.encode(instagram_handle, forKey: .instagram_handle)
    }
}

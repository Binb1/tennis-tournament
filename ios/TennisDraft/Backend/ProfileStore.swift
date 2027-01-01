import Foundation
import Supabase

/// My socials, for the Profile tab and its settings (src/pages/Profile.tsx). My season comes from the `SeasonStore`.
@Observable
final class ProfileStore {
    let userID: UUID
    private(set) var xHandle: String?
    private(set) var instagramHandle: String?
    private(set) var error: String?
    /// When they come from the offline copy: from when.
    private(set) var offlineSince: Date?

    init(userID: UUID) { self.userID = userID }

    /// Shows what it had while it reads again.
    func load() async {
        do {
            let (handle, since) = try await Offline.read {
                let handles: [Socials] = try await supabase.from("profiles").select("x_handle, instagram_handle").eq("id", value: userID).execute().value
                return handles.first
            }
            offlineSince = since
            xHandle = handle?.x_handle
            instagramHandle = handle?.instagram_handle
            error = nil
        } catch {
            if !wasCancelled(error) { self.error = errorText(error) }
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

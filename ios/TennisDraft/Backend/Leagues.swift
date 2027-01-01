import Foundation
import Supabase

/// Friend leagues (src/lib/leagues.ts, migration 0020): a group of players with an invite code. Only a filter on the
/// season ranking; the game is the same for everyone.
nonisolated struct League: Decodable, Hashable, Identifiable, Sendable {
    struct Member: Decodable, Hashable, Identifiable, Sendable {
        struct Profile: Decodable, Hashable, Sendable {
            let username: String
            let deletedAt: String?
            enum CodingKeys: String, CodingKey {
                case username
                case deletedAt = "deleted_at"
            }
        }

        let userID: UUID
        let profile: Profile?
        var id: UUID { userID }
        var isDeleted: Bool { profile?.deletedAt != nil }
        /// The website's `displayName`.
        var name: String { profile.flatMap { $0.deletedAt == nil ? $0.username : nil } ?? String(localized: .commonDeletedUser) }

        enum CodingKeys: String, CodingKey {
            case userID = "user_id"
            case profile = "profiles"
        }
    }

    let id: UUID
    let name: String
    let code: String
    let ownerID: UUID
    let members: [Member]

    var memberIDs: Set<UUID> { Set(members.map(\.userID)) }
    /// What a friend opens to join: the app, or the website without it.
    var inviteURL: URL { Backend.website.appending(path: "rejoindre/\(code)") }

    enum CodingKeys: String, CodingKey {
        case id, name, code
        case ownerID = "owner_id"
        case members = "league_members"
    }

    static let maximum = 3

    /// The leagues I am a member of, oldest first. (An admin can read every league: only mine are listed.)
    static func mine(_ userID: UUID) async throws -> [League] {
        let leagues: [League] = try await supabase.from("leagues")
            .select("id, name, code, owner_id, created_at, league_members(user_id, joined_at, profiles(username, deleted_at))")
            .order("created_at").execute().value
        return leagues.filter { $0.memberIDs.contains(userID) }
    }
}

/// What an invitation says before joining: the league, who made it, and whether I am in it already.
nonisolated struct LeagueInvite: Decodable, Sendable {
    let id: UUID
    let name: String
    let owner: String
    let members: Int
    let is_member: Bool

    /// nil when no league has this code.
    static func load(code: String) async throws -> LeagueInvite? {
        let found: [LeagueInvite] = try await supabase.rpc("league_by_code", params: ["p_code": code]).execute().value
        return found.first
    }
}

/// What a player can do to a league: the website's calls, one for one.
nonisolated enum LeagueAction: Sendable {
    case create(name: String)
    /// `via`: "code" typed in, or invitation "link".
    case join(code: String, via: String)
    case rename(League, name: String)
    case newCode(League)
    case remove(League, userID: UUID)
    case leave(League)

    /// The league's id when the call returns it (create, join).
    @discardableResult func run() async throws -> UUID? {
        switch self {
        case .create(let name): return try await Self.call("create_league", ["p_name": name], returns: true)
        case .join(let code, _): return try await Self.call("join_league", ["p_code": code], returns: true)
        case .rename(let league, let name): try await Self.call("rename_league", ["p_league_id": league.id.uuidString.lowercased(), "p_name": name])
        case .newCode(let league): try await Self.call("reset_league_code", ["p_league_id": league.id.uuidString.lowercased()])
        case .remove(let league, let userID):
            try await Self.call("remove_league_member", ["p_league_id": league.id.uuidString.lowercased(), "p_user_id": userID.uuidString.lowercased()])
        case .leave(let league): try await Self.call("leave_league", ["p_league_id": league.id.uuidString.lowercased()])
        }
        return nil
    }

    @discardableResult private static func call(_ function: String, _ arguments: [String: String], returns: Bool = false) async throws -> UUID? {
        if returns { return try await supabase.rpc(function, params: arguments).execute().value }
        try await supabase.rpc(function, params: arguments).execute()
        return nil
    }

    /// The website's event, once the call went through.
    var event: Analytics.Event? {
        switch self {
        case .create: .leagueCreated
        case .join(_, let via): .leagueJoined(via: via)
        default: nil
        }
    }
}

/// A call that failed, in the player's language.
func leagueError(_ error: Error) -> String {
    dbError((error as? PostgrestError)?.message ?? errorText(error))
}

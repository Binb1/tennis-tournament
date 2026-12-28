import Foundation

/// The players this phone has blocked. Kept on the phone only: nothing is sent to the database.
/// Blocking replaces a player's name by "Hidden player" in the app. Ranks do not change.
@Observable
final class BlockedPlayers {
    private let defaults: UserDefaults
    /// Player id to the name they had when blocked, so that Settings can offer to unblock them.
    private(set) var names: [String: String]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        names = defaults.dictionary(forKey: "blocked-players") as? [String: String] ?? [:]
    }

    func isBlocked(_ id: UUID?) -> Bool { id.map { names[$0.uuidString] != nil } ?? false }

    func block(_ id: UUID, name: String) { save(names.merging([id.uuidString: name]) { _, new in new }) }

    func unblock(_ id: String) { save(names.filter { $0.key != id }) }

    /// What to show for a player: their name, or "Hidden player". Every screen asks here.
    func name(of id: UUID?, _ name: String) -> String {
        isBlocked(id) ? String(localized: .playerHidden) : name
    }

    private func save(_ names: [String: String]) {
        self.names = names
        defaults.set(names, forKey: "blocked-players")
    }
}

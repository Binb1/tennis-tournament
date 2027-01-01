import SwiftUI

/// A row of a ranking: the rank, a name with one line under it, and the points. Used by the season and by a league.
/// It opens the player's page, mine the Profile tab; a long press offers to report or block them.
struct StandingRow: View {
    /// nil before the season starts, as are the points.
    let rank: String?
    /// The figures of the last rank.
    var digits = 2
    let id: UUID
    let name: String
    var detail: String?
    let points: Int?
    let mine: Bool
    /// The account is gone: it opens nothing.
    var deleted = false
    /// The ranking's name, for a report.
    let place: String
    /// Takes the player out of the ranking: the owner of a league.
    var remove: (() -> Void)?
    @Environment(BlockedPlayers.self) private var blocked
    @Environment(\.openTab) private var openTab

    var body: some View {
        // One view whatever is in it: the list then knows its rows without making them all.
        VStack {
            if mine {
                Button { openTab(.profile) } label: { row }
            } else if deleted, remove == nil {
                row
            } else {
                PlayerMenu(id: id, name: name, place: place, remove: remove, opensPage: !deleted) { row }
            }
        }
    }

    private var row: some View {
        let name = blocked.name(of: id, name)
        return AdaptiveStack(spacing: Space.item) {
            HStack(spacing: Space.item) {
                if let rank { Rank(text: rank, digits: digits) }
                VStack(alignment: .leading, spacing: Space.line) {
                    Text(mine ? "\(name) \(String(localized: .seasonMe))" : name).font(.headline)
                    if let detail { SecondLine(detail) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let points {
                Text("\(Text(points, format: .number).font(.headline).foregroundStyle(.white)) \(Text(.seasonPts))")
                    .font(.subheadline).monospacedDigit().foregroundStyle(.quiet).layoutPriority(1)
            }
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

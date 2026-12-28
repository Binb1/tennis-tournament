import SwiftUI

/// A row of a ranking: the rank, a name with one line under it, and the points. Used by the season and by a league.
/// Tapping another player offers to report or block them.
struct StandingRow: View {
    let rank: String
    let id: UUID
    let name: String
    var detail: String?
    let points: Int
    let mine: Bool
    /// The ranking's name, for a report.
    let place: String
    @Environment(BlockedPlayers.self) private var blocked
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if mine { row } else { PlayerMenu(id: id, name: name, place: place) { row }.buttonStyle(.plain) }
        }
        // Flat, as a thousand blurred cards would not scroll smoothly; mine is lighter.
        .listRowBackground(Frost(flat: true).overlay { if mine { Color.white.opacity(0.18) } })
    }

    private var row: some View {
        let name = blocked.name(of: id, name)
        return AdaptiveStack(spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(verbatim: rank).font(.headline).monospacedDigit().frame(minWidth: 36, alignment: .leading)
                VStack(alignment: .leading, spacing: 3) {
                    Text(mine ? "\(name) \(String(localized: .seasonMe))" : name).font(.headline)
                    if let detail { Text(detail).font(.subheadline).foregroundStyle(.quiet) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 6))
                : AnyLayout(VStackLayout(alignment: .trailing, spacing: 3))
            layout {
                Text(points, format: .number).font(.title3.bold()).monospacedDigit()
                Text(.seasonPts).font(.caption).foregroundStyle(.quiet)
            }
        }
        .rowPadding()
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

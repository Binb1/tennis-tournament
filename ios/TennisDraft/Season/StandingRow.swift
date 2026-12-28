import SwiftUI

/// A row of a ranking: the rank, a name with one line under it, and the points. Used by the season and by a league.
struct StandingRow: View {
    let rank: String
    let name: String
    var detail: String?
    let points: Int
    var mine = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        AdaptiveStack(spacing: 12) {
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
        .accessibilityElement(children: .combine)
    }
}

extension View {
    /// The background of a ranking's row: flat, as a thousand blurred cards would not scroll smoothly; mine is lighter.
    func standingBackground(mine: Bool) -> some View {
        listRowBackground(Frost(flat: true).overlay { if mine { Color.white.opacity(0.18) } })
    }
}

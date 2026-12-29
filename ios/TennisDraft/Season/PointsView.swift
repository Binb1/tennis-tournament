import SwiftUI

/// How points are scored (src/pages/Points.tsx), with the numbers of `Category`.
struct PointsView: View {
    @State private var category = Category.grandSlam

    /// Typical draw by category: 28 or 32 players for a 250 and a 500, 96 or 128 for a Masters 1000 and a Slam.
    private var rounds: Int { category == .atp250 || category == .atp500 ? 5 : 7 }

    /// The name the database gives a round: counted back from the final, then "1er tour", "2e tour"...
    private func name(left: Int) -> String {
        let last = ["Finale", "Demies", "Quarts", "8es de finale"]
        let n = rounds - left
        return roundName(left < last.count ? last[left] : n == 1 ? "1er tour" : "\(n)e tour")
    }

    var body: some View {
        CourtList {
            Section {
                VStack(alignment: .leading, spacing: Space.line) {
                    Text(.pointsLead).font(.title3.bold())
                    Text(.pointsLeadSub).foregroundStyle(.quiet)
                }
                .wholeHeight()
            }

            Section {
                Picker(selection: $category) {
                    ForEach(Category.allCases, id: \.self) { Text($0.label).tag($0) }
                } label: { Text(.pointsCategoryLabel) }
                ForEach((0..<rounds).reversed(), id: \.self) { left in
                    RowLabel(title: name(left: left), value: points(Category.weight(left: left) * category.multiplier))
                }
                Text(.pointsStep1Note).font(.subheadline).foregroundStyle(.quiet)
            } header: {
                CourtHeader(.pointsStep1)
            }

            Section {
                ForEach(Category.allCases, id: \.self) { RowLabel(title: $0.label, value: "×\($0.multiplier)") }
                Text(.pointsStep2Note).font(.subheadline).foregroundStyle(.quiet)
            } header: {
                CourtHeader(.pointsStep2)
            }

            Section {
                RowLabel(title: String(localized: .pointsLastStandingTitle), subtitle: String(localized: .pointsLastStandingText))
                RowLabel(title: String(localized: .pointsChampionTitle), subtitle: String(localized: .pointsChampionText))
                Text(.pointsBonusNote(small: String(Category.atp250.bonusPoints), big: String(Category.grandSlam.bonusPoints))).font(.subheadline).foregroundStyle(.quiet)
            } header: {
                CourtHeader(.pointsStep3)
            }

            // Ten first rounds of a 250 against one semi-final of a Slam.
            Section {
                RowLabel(title: String(localized: .pointsCompareMany(count: 10)), value: points(10 * Category.weight(left: 4) * Category.atp250.multiplier))
                RowLabel(title: String(localized: .pointsCompareOne), value: points(Category.weight(left: 1) * Category.grandSlam.multiplier))
                Text(.pointsStep4Note).font(.subheadline).foregroundStyle(.quiet)
            } header: {
                CourtHeader(.pointsStep4)
            }

            Section { NavigationLink(.pointsRules, value: SeasonPage.rules) }
        }
        .navigationTitle(.pointsTitle)
    }

    private func points(_ value: Int) -> String { "\(value) \(String(localized: .pointsPts))" }
}

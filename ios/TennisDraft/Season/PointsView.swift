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
        CourtPage {
            PageHeader(title: String(localized: .pointsTitle)) {
                VStack(spacing: Space.line) {
                    Text(.pointsLead).font(.headline)
                    Text(.pointsLeadSub).font(.subheadline).foregroundStyle(.quiet)
                }
                .multilineTextAlignment(.center)
            }
        } content: {
            Section {
                categories.onCourtRow()
            } header: {
                CourtHeader(.pointsStep1)
            }
            Section {
                ForEach((0..<rounds).reversed(), id: \.self) { left in
                    RoundRow(name: name(left: left), weight: Category.weight(left: left), category: category)
                }
            } footer: {
                Text(.pointsStep1Note)
            }

            Section {
                AdaptiveStack(alignment: .top, spacing: 8) {
                    ForEach(Category.allCases, id: \.self) { category in
                        VStack(spacing: 0) {
                            Text(verbatim: "×\(category.multiplier)").font(.display(40))
                            Text(category.label).font(.caption).foregroundStyle(.quiet).multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .combine)
                    }
                }
            } header: {
                CourtHeader(.pointsStep2)
            } footer: {
                Text(.pointsStep2Note)
            }

            Section {
                RowLabel(title: String(localized: .pointsLastStandingTitle), subtitle: String(localized: .pointsLastStandingText))
                RowLabel(title: String(localized: .pointsChampionTitle), subtitle: String(localized: .pointsChampionText))
            } header: {
                CourtHeader(.pointsStep3)
            } footer: {
                Text(.pointsBonusNote(small: String(Category.atp250.bonusPoints), big: String(Category.grandSlam.bonusPoints)))
            }

            // Ten first rounds of a 250 against one semi-final of a Slam.
            Section {
                RowLabel(title: String(localized: .pointsCompareMany(count: 10)), value: points(10 * Category.weight(left: 4) * Category.atp250.multiplier))
                RowLabel(title: String(localized: .pointsCompareOne), value: points(Category.weight(left: 1) * Category.grandSlam.multiplier))
            } header: {
                CourtHeader(.pointsStep4)
            } footer: {
                Text(.pointsStep4Note)
            }

            Section { NavigationLink(value: SeasonPage.rules) { Text(.pointsRules).chevron() } }
        }
        .barTitle(String(localized: .pointsTitle))
        .sensoryFeedback(.selection, trigger: category)
    }

    /// The kind of tournament the rounds are counted for.
    private var categories: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(Category.allCases.reversed(), id: \.self) { item in
                    Button { withAnimation(.snappy) { category = item } } label: {
                        Text(item.label).chip(tint: item == category ? .white : nil).contentShape(.rect.inset(by: -7))
                    }
                    .buttonStyle(.pressable)
                    .accessibilityAddTraits(item == category ? .isSelected : [])
                }
            }
            .padding(.horizontal, Space.card)
            .padding(.vertical, 6)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -Space.card) // out to the edges of the screen
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(.pointsCategoryLabel))
    }
}

private func points(_ value: Int) -> String { "\(value) \(String(localized: .pointsPts))" }

/// A round and its points, over a bar as long as its weight.
private struct RoundRow: View {
    let name: String
    let weight: Int
    let category: Category

    var body: some View {
        VStack(spacing: 8) {
            RowLabel(title: name, value: points(weight * category.multiplier))
            Capsule().fill(.white.opacity(0.14)).frame(height: 5)
                .overlay(alignment: .leading) {
                    // Against the final of a Grand Slam: a round grows with its place and with the tournament.
                    Capsule().fill(.white).containerRelativeFrame(.horizontal) { width, _ in
                        (width - 4 * Space.card) * Double(weight * category.multiplier) / Double(Category.weight(left: 0) * Category.grandSlam.multiplier)
                    }
                }
                .clipShape(.capsule)
                .accessibilityHidden(true)
        }
    }
}

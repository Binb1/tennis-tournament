import SwiftUI

/// How the game works (src/pages/Rules.tsx), in one page.
struct RulesView: View {
    var body: some View {
        CourtList {
            Section {
                VStack(alignment: .leading, spacing: Space.line) {
                    Text(.rulesTagline).font(.title3.bold())
                    Text(.rulesIntro).foregroundStyle(.quiet)
                }
                .wholeHeight()
            }
            rule(.rulesPickTitle, [.rulesPick1, .rulesPick2, .rulesPick3, .rulesPick4])
            rule(.rulesLockTitle, [.rulesLock1, .rulesLock2, .rulesLock3, .rulesLock4])
            rule(.rulesOutTitle, [.rulesOut1, .rulesOut2, .rulesOut3, .rulesOut4])
            rule(.rulesWinTitle, [.rulesWin1, .rulesWin2])
            rule(.rulesChampionTitle, [.rulesChampion1, .rulesChampion2])
            rule(.rulesReprieveTitle, [.rulesReprieve1, .rulesReprieve2])
            rule(.rulesSeasonTitle, [.rulesSeason2, .rulesSeason3, .rulesSeason4], first: seasonSummary)
        }
        .navigationTitle(.rulesTitle)
    }

    /// The first rule of the season, then the link to the page that explains the points.
    @ViewBuilder private var seasonSummary: some View {
        Text(String(localized: .rulesSeason1(link: "")).trimmingCharacters(in: .whitespaces))
        NavigationLink(.rulesSeason1Link, value: SeasonPage.points)
    }

    private func rule(_ title: LocalizedStringResource, _ items: [LocalizedStringResource], first: some View = EmptyView()) -> some View {
        Section {
            first
            ForEach(items.indices, id: \.self) { Text(items[$0]) }
        } header: {
            CourtHeader(title)
        }
    }
}

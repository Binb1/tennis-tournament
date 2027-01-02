import SwiftUI

/// How to play (src/pages/Rules.tsx): a tournament to try, then the four things to know as pictures. Every rule is one tap away.
struct RulesView: View {
    var body: some View {
        CourtPage {
            PageHeader(title: String(localized: .gameTitle)) {
                VStack(spacing: Space.line) {
                    Text(.rulesTagline).font(.headline)
                    Text(.gameTryIntro).font(.subheadline).foregroundStyle(.quiet)
                }
                .multilineTextAlignment(.center)
            }
        } content: {
            Section { TryIt().onCourtRow() }
            Section { Facts().onCourtRow() } header: { CourtHeader(.gameFour) }
            Section {
                NavigationLink(value: SeasonPage.everyRule) { Text(.gameEvery).chevron() }
                NavigationLink(value: SeasonPage.points) { Text(.gameHowPoints).chevron() }
            }
        }
        .barTitle(String(localized: .gameTitle))
    }
}

/// Every rule, by subject.
struct EveryRuleView: View {
    private let rules: [(title: LocalizedStringResource, lines: [LocalizedStringResource])] = [
        (.rulesPickTitle, [.rulesPick1, .rulesPick2, .rulesPick3, .rulesPick4]),
        (.rulesLockTitle, [.rulesLock1, .rulesLock2, .rulesLock3, .rulesLock4]),
        (.rulesOutTitle, [.rulesOut1, .rulesOut2, .rulesOut3, .rulesOut4]),
        (.rulesWinTitle, [.rulesWin1, .rulesWin2]),
        (.rulesChampionTitle, [.rulesChampion1, .rulesChampion2]),
        (.rulesReprieveTitle, [.rulesReprieve1, .rulesReprieve2]),
        (.rulesSeasonTitle, [.rulesSeason1, .rulesSeason2, .rulesSeason3, .rulesSeason4]),
    ]

    var body: some View {
        CourtList {
            Section {
                ForEach(rules.indices, id: \.self) { rule in
                    DisclosureGroup {
                        ForEach(rules[rule].lines.indices, id: \.self) { Text(rules[rule].lines[$0]).foregroundStyle(.quiet) }
                    } label: {
                        Text(rules[rule].title).font(.headline)
                    }
                }
            }
        }
        .pageTitle(.gameEvery)
    }
}

// MARK: - The four things to know

/// Four rules as pictures, side by side: one card, and the edge of the next.
private struct Facts: View {
    /// On the screen: the two little scenes play then.
    @State private var seen = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        strip.onScrollVisibilityChange(threshold: typeSize.isAccessibilitySize ? 0.05 : 0.3) { if $0 { seen = true } }
    }

    @ViewBuilder private var strip: some View {
        if typeSize.isAccessibilitySize {
            VStack(spacing: Space.item) { cards }
        } else {
            ScrollView(.horizontal) {
                HStack(spacing: Space.item) {
                    cards.containerRelativeFrame(.horizontal) { width, _ in width * 0.8 }
                }
                .fixedSize(horizontal: false, vertical: true) // all as high as the highest
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, Space.card, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
            .padding(.horizontal, -Space.card) // out to the edges of the screen
        }
    }

    @ViewBuilder private var cards: some View {
        Fact(title: .gameStayTitle, line: .gameStayLine) {
            HStack(alignment: .bottom, spacing: 0) {
                moment(.won, .shellResultWon)
                moment(.lost, .shellResultLost)
            }
        }
        Fact(title: .gameOnceTitle, line: .gameOnceLine) {
            HStack(spacing: 10) {
                // Four favourites, the first two already used.
                ForEach(Array(["ESP", "ITA", "GER", "SRB"].enumerated()), id: \.offset) { place, country in
                    FlagDisc(player: Player(id: UUID(), name: country, seed: nil, country: country, ranking: nil), size: 52)
                        .opacity(place < 2 ? 0.45 : 1)
                        .overlay { if place < 2 { Capsule().frame(width: 62, height: 2.5).rotationEffect(.degrees(-45)) } }
                }
            }
        }
        Fact(title: .gameLockTitle, line: .gameLockLine) { LockDay() }
        Fact(title: .gameWinTitle, line: .gameWinLine) {
            HStack(spacing: 24) {
                Image(systemName: "trophy.fill").font(.system(size: 58))
                // Everyone who joined, and the two who are still in.
                Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                    ForEach(0..<4, id: \.self) { row in
                        GridRow {
                            ForEach(0..<6, id: \.self) { seat in
                                let still = [8, 15].contains(row * 6 + seat)
                                Circle().fill(.white.opacity(still ? 1 : 0.25)).frame(width: 15, height: 15)
                            }
                        }
                    }
                }
            }
        }
    }

    private func moment(_ kind: PixelResult.Kind, _ word: LocalizedStringResource) -> some View {
        VStack(spacing: 6) {
            Group { if seen { PixelResult(kind: kind, id: nil) } }.frame(width: 100, height: 64)
            Text(word).font(.subheadline.weight(.semibold))
        }
        .frame(maxWidth: .infinity)
    }
}

/// A rule as a picture, its name and one line.
private struct Fact<Picture: View>: View {
    let title, line: LocalizedStringResource
    @ViewBuilder let picture: Picture

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            picture.frame(maxWidth: .infinity).frame(height: 104).padding(.bottom, Space.row)
                .dynamicTypeSize(...DynamicTypeSize.xxLarge) // a picture: the words under it say the same
                .accessibilityHidden(true)
            Text(title).font(.headline)
            Text(line).font(.subheadline).foregroundStyle(.quiet)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(Space.card)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .pane()
        .accessibilityElement(children: .combine)
    }
}

/// The line of a day: the picks are open, they lock, the first match starts ten minutes later.
private struct LockDay: View {
    var body: some View {
        GeometryReader { area in
            let width = area.size.width, lock = width * 0.58, match = width * 0.88, line = area.size.height / 2
            Capsule().fill(.white.opacity(0.25)).frame(height: 6).position(x: width / 2, y: line)
            Capsule().fill(.white).frame(width: lock, height: 6).position(x: lock / 2, y: line)
            Text(.gameChangeMind).font(.subheadline.weight(.semibold)).fixedSize().position(x: lock / 2 - 14, y: line - 24)
            Image(systemName: "lock.fill").font(.headline).foregroundStyle(.ballInk)
                .frame(width: 42, height: 42).background(.white, in: .circle).position(x: lock, y: line)
            Circle().fill(.white).frame(width: 16, height: 16).position(x: match, y: line)
            hour(10, 50).position(x: lock, y: line + 36)
            hour(11, 0).position(x: match, y: line + 36)
        }
    }

    private func hour(_ hour: Int, _ minute: Int) -> some View {
        let date = Calendar.current.date(from: DateComponents(year: 2027, month: 1, day: 1, hour: hour, minute: minute)) ?? .now
        return Text(date, format: .dateTime.hour(.defaultDigits(amPM: .omitted)).minute()).font(.subheadline.weight(.semibold)).monospacedDigit().fixedSize()
    }
}

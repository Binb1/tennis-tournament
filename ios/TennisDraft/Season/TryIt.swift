import SwiftUI

/// A tournament of three rounds to play on the spot, with the real rules (src/components/rules/TryIt.tsx). Nothing is sent or saved.
private struct Trial {
    /// Made-up players, the best first.
    private static let players = [
        ("Moreau", "FRA"), ("Silva", "BRA"), ("Keller", "GER"), ("Rossi", "ITA"), ("Novak", "CZE"), ("Larsson", "SWE"), ("Ortega", "ESP"), ("Walsh", "GBR"),
    ].enumerated().map { Player(id: UUID(), name: $1.0, seed: $0 + 1, country: $1.1, ranking: nil) }

    static let rounds = ["Quarts", "Demies", "Finale"]
    /// The points of each round, at an ATP 250, then those of the title.
    static let worth = rounds.indices.map { Category.atp250.roundPoints(idx: $0 + 1, lastIdx: rounds.count) }
    static let title = Category.atp250.bonusPoints

    /// The two players of each match, in the order of the draw.
    private(set) var matches = [[0, 7], [3, 4], [2, 5], [1, 6]].map { $0.map { players[$0] } }
    private(set) var round = 0
    /// My player of each round played, this one included once it is.
    private(set) var picks: [Player] = []
    var chosen: Player?
    /// Who goes through, once the round is played.
    private(set) var winners: [Player]?

    var played: Bool { winners != nil }
    var won: Bool { chosen.map { winners?.contains($0) == true } ?? false }
    var out: Bool { played && !won }
    var champion: Bool { won && round == Self.rounds.count - 1 }
    var over: Bool { out || champion }
    var points: Int { Self.worth.prefix(round + (won ? 1 : 0)).reduce(0, +) + (champion ? Self.title : 0) }

    /// Picked in an earlier round.
    func used(_ player: Player) -> Bool { picks.prefix(round).contains(player) }

    mutating func play() {
        guard let chosen, !played else { return }
        winners = matches.map { winner(of: $0, mine: chosen) }
        picks.append(chosen)
    }

    /// My first player always goes through. In the semi-finals the better seed wins, unless I have used him: there is always someone
    /// left to pick. The final is open: mine wins six times out of ten.
    private func winner(of match: [Player], mine: Player) -> Player {
        let better = match.min { $0.seed! < $1.seed! }!, other = match.first { $0 != better }!
        switch round {
        case 0: return match.contains(mine) ? mine : better
        case 1: return used(better) && !used(other) ? other : better
        default: return Double.random(in: 0..<1) < 0.6 ? mine : match.first { $0 != mine }!
        }
    }

    mutating func next() {
        guard won, !champion, let winners else { return }
        matches = stride(from: 0, to: winners.count, by: 2).map { [winners[$0], winners[$0 + 1]] }
        self.winners = nil
        chosen = nil
        round += 1
    }
}

/// The trial: my player on my half of the court, with the one button to press, and under it the matches to choose him from.
struct TryIt: View {
    @State private var trial = Trial()
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The two no longer fit on a screen: the matches come first, the button and the result after them.
    private var large: Bool { typeSize.isAccessibilitySize }

    var body: some View {
        VStack(spacing: Space.item) {
            if large { matches }
            court
            if !large { matches }
        }
        .sensoryFeedback(.selection, trigger: trial.chosen) { $1 != nil }
        .sensoryFeedback(trigger: trial.played) { _, played in played ? (trial.won ? .success : .warning) : nil }
    }

    // MARK: My half of the court

    private var court: some View {
        HalfCourt {
            Text(roundName(Trial.rounds[trial.round])).font(.display(24, relativeTo: .title3)).textCase(.uppercase)
                .contentTransition(.opacity).accessibilityAddTraits(.isHeader)
            Text(points(Trial.worth[trial.round])).font(.subheadline)
        } right: {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(verbatim: "\(trial.points)").font(.display(40, relativeTo: .title)).rolling(trial.points)
                Text(.pointsPts).font(.display(24, relativeTo: .title3)).textCase(.uppercase)
            }
            .padding(.vertical, -4) // the font's own air
            .accessibilityElement(children: .combine)
        } back: {
            VStack(alignment: .leading, spacing: 8) {
                standing
                button
            }
            .padding(.bottom, 4)
        } beside: {
            AdaptiveStack(spacing: 8) { ForEach(Trial.rounds.indices, id: \.self, content: step) }
        }
    }

    /// My player in big letters and what he has to do; then how it went.
    private var standing: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: Space.item) {
                Group {
                    if trial.over {
                        Text(trial.champion ? .gameYouWin : .gameYouAreOut).font(.display(30)).lineLimit(2)
                    } else {
                        HStack(spacing: Space.item) {
                            FlagDisc(player: trial.chosen, size: 42)
                            Text(trial.chosen?.name ?? String(localized: .gameYourPick)).font(.display(54)).lineLimit(1)
                        }
                    }
                }
                .textCase(.uppercase)
                .minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .id("\(trial.over) \(trial.chosen?.name ?? "")")
                .transition(.arrive)
                if trial.played { PixelResult(kind: trial.won ? .won : .lost, id: nil).padding(.vertical, -6).transition(.opacity) } // only the balls fly there
            }
            .frame(minHeight: 65) // of a name: the button stays where it is
            Text(news).font(.subheadline)
                .lineLimit(large ? 12 : 2, reservesSpace: !large)
                .contentTransition(.opacity)
        }
        .accessibilityElement(children: .combine)
    }

    private var news: String {
        guard let player = trial.chosen else { return String(localized: trial.round == 0 ? .gamePickOne : .gamePickNew) }
        if trial.champion { return String(localized: .gameSaidTitle(count: Trial.title)) }
        if trial.out { return String(localized: .gameSaidLost(name: player.name, count: trial.points)) }
        return String(localized: trial.won ? .gameSaidWon(name: player.name) : .gameMustWin(name: player.name))
    }

    /// Yellow while there is something to do: not before a player is chosen, nor once the tournament is over.
    private var button: some View {
        PrimaryButton(
            title: trial.over ? .gameAgain : trial.played ? .gameNextRound : .gamePlay,
            style: trial.chosen == nil || trial.over ? .secondary : .primary, action: press
        )
        .disabled(trial.chosen == nil)
    }

    private func press() {
        withAnimation(.arrive) {
            if trial.over { trial = Trial() } else if trial.played { trial.next() } else { trial.play() }
        }
        guard trial.played else { return }
        AccessibilityNotification.Announcement(news).post()
        Analytics.track(.tryRoundPlayed(round: Trial.rounds[trial.round], won: trial.won))
        if trial.over { Analytics.track(.tryFinished(champion: trial.champion, points: trial.points)) }
    }

    /// A round of my run: my player, or what it will bring.
    private func step(_ round: Int) -> some View {
        let player = trial.picks.indices.contains(round) ? trial.picks[round] : nil
        let lost = round == trial.round && trial.out
        return HStack(spacing: 8) {
            FlagDisc(player: player, size: 34)
            VStack(alignment: .leading, spacing: 0) {
                Text(roundShort(Trial.rounds[round])).font(.display(20, relativeTo: .headline))
                Text(player?.name ?? points(Trial.worth[round])).font(.footnote).strikethrough(lost)
            }
            .lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .opacity(round > trial.round || lost ? 0.6 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: [
            roundName(Trial.rounds[round]), player?.name ?? points(Trial.worth[round]),
            player == nil ? nil : String(localized: lost ? .shellResultLost : .shellResultWon),
        ].compactMap { $0 }.joined(separator: ", ")))
    }

    private func points(_ value: Int) -> String { "+\(String(localized: .stakePts(n: String(value))))" }

    // MARK: The matches

    /// Four matches two by two: the winners of a line meet in the next round.
    private var matches: some View {
        let two = trial.matches.count == 4 && typeSize < .xxLarge
        return LazyVGrid(columns: Array(repeating: GridItem(spacing: Space.item), count: two ? 2 : 1), spacing: Space.item) {
            ForEach(trial.matches, id: \.self) { match in
                VStack(spacing: 0) {
                    row(match[0])
                    RowDivider()
                    row(match[1])
                }
                .pane()
                .accessibilityElement(children: .contain)
                .accessibilityLabel(Text(.gameAgainst(a: match[0].name, b: match[1].name)))
                .transition(.arrive)
            }
        }
    }

    private func row(_ player: Player) -> some View {
        let mine = trial.chosen == player, through = trial.winners?.contains(player)
        let used = !trial.played && trial.used(player)
        return Button { choose(player) } label: {
            HStack(spacing: 8) {
                Text("\(player.flag ?? "")  \(Text(player.name).strikethrough(through == false))  \(Text(verbatim: "[\(player.seed!)]").font(.footnote))")
                    .font(.headline).lineLimit(1).minimumScaleFactor(0.7)
                    .opacity(through == false || used ? 0.6 : 1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if through == true {
                    Image(systemName: "checkmark").font(.subheadline.weight(.bold)).transition(.opacity)
                } else if used {
                    Text(.gameUsed).font(.footnote)
                }
            }
            .frame(minHeight: 20) // 44 with the row's own air
        }
        .foregroundStyle(mine ? .ballInk : .white)
        .disabled(used || trial.played)
        .padding(.horizontal, Space.card).padding(.vertical, Space.row)
        .background { if mine { Color.white } }
        .accessibilityLabel(Text(verbatim: "\(player.name) [\(player.seed!)]"))
        .accessibilityValue(Text(used ? .gameUsed : through.map { $0 ? .shellResultWon : .shellResultLost } ?? ""))
        .accessibilityAddTraits(mine ? .isSelected : [])
    }

    private func choose(_ player: Player) {
        if trial.round == 0, trial.chosen == nil { Analytics.track(.tryStarted) }
        withAnimation(.arrive) { trial.chosen = player }
    }
}

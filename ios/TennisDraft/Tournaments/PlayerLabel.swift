import SwiftUI

extension Player {
    /// "🇮🇹 Jannik Sinner".
    var title: String { [flag, name].compactMap { $0 }.joined(separator: " ") }
    /// "Davidovich Fokina".
    var familyName: String { name.split(separator: " ", maxSplits: 1).last.map(String.init) ?? name }
    var shortName: String { name.split(separator: " ").last.map(String.init) ?? name }
}

extension TournamentDetail {
    func opponent(of player: Player, in round: Round) -> Player? {
        match(of: player, in: round)?.playerIDs.first { $0 != player.id }.flatMap { draw.players[$0] }
    }

    /// A player's match in a round: "vs Flavio Cobolli (#18) · 30 Dec, 14:00", or how it went.
    func matchLine(_ player: Player, in round: Round) -> String? {
        guard let match = match(of: player, in: round), !match.isBye else { return nil }
        let other = opponent(of: player, in: round)
        let ranking = other?.ranking.map { " (#\($0))" } ?? ""
        let opponent = (other?.name ?? String(localized: .matchTbd)) + ranking
        let parts: [String?] = if match.status == .done, let winner = match.winnerID {
            [String(localized: winner == player.id ? .matchBeat(opp: opponent) : .matchBeatenBy(opp: opponent)), match.score]
        } else {
            [match.status == .live ? String(localized: .matchLive) : nil, String(localized: .matchVs(opp: opponent)),
             match.scheduledAt.map(formatMatchTime)]
        }
        return parts.compactMap { $0 }.joined(separator: " · ")
    }
}

extension TournamentDetail.MyPick {
    /// "Meets Sinner · Quarter-finals".
    var meetsShort: String { String(localized: .tournamentClashAt(player: player.shortName, round: roundName(round.name))) }
}

/// A player's flag on a disc of glass; a "?" until he is known.
struct FlagDisc: View {
    private let sign: String
    private let size: CGFloat

    init(player: Player?, size: CGFloat = 42) { self.init(country: player?.country, name: player?.name ?? "?", size: size) }

    /// Without a flag: the first letter of the name.
    init(country: String?, name: String, size: CGFloat = 42) {
        sign = Flag.emoji(country) ?? String(name.prefix(1))
        self.size = size
    }

    var body: some View {
        Text(verbatim: sign)
            .font(.custom("Archivo", fixedSize: size * 0.5).weight(.semibold))
            .foregroundStyle(.quiet)
            .frame(width: size, height: size)
            .background(.white.opacity(0.12), in: .circle)
            .glassEdge(.circle)
            .accessibilityHidden(true)
    }
}

/// A player in a row: flag, name, seed and ranking, one line about him, and what picking him changes.
struct PlayerLabel: View {
    let player: Player
    var subtitle: String?
    var notes: [String] = []
    /// Notes about a sure loss, in red.
    var warnings: [String] = []
    /// My pick, which a tap changes.
    var change = false

    var body: some View {
        AdaptiveStack(spacing: Space.item) {
            FlagDisc(player: player)
            VStack(alignment: .leading, spacing: Space.line) {
                Text("\(Text(player.name).font(.headline))\(Text(verbatim: seed).foregroundStyle(.quiet))")
                ForEach([subtitle].compactMap { $0 } + notes, id: \.self) { SecondLine($0) }
                ForEach(warnings, id: \.self) { Text($0).font(.subheadline).foregroundStyle(.danger) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if change {
                Text(.tournamentChange).chip()
            } else if let ranking = player.ranking {
                Text(verbatim: "#\(ranking)").font(.subheadline).monospacedDigit().foregroundStyle(.quiet)
            }
        }
        .multilineTextAlignment(.leading)
        .accessibilityElement(children: .combine)
    }

    private var seed: String { player.seed.map { "  [\($0)]" } ?? "" }
}

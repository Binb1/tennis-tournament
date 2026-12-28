import SwiftUI

/// A match: its two players, the winner in bold, with the games of each set; or when it is played.
struct MatchView: View {
    enum Size {
        /// A row of a list.
        case row
        /// A card of the bracket: short names.
        case card
        /// The next round, beside the cards: only who comes there.
        case brief
    }

    let match: BracketMatch
    var size = Size.row
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric private var setWidth = 18

    var body: some View {
        VStack(alignment: .leading, spacing: size == .row ? 6 : 2) {
            side(0)
            side(1)
            if size != .brief, let when = match.when {
                Text(when).font(size == .row ? .subheadline : .caption).foregroundStyle(.quiet).padding(.horizontal, inset)
            }
        }
        .font(size == .row ? .body : .subheadline)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(match.sentence)
    }

    private var inset: CGFloat { size == .row ? 0 : 8 }

    private func side(_ index: Int) -> some View {
        let side = match.sides[index], won = match.winner == index, lost = match.winner != nil && !won
        return AdaptiveStack(spacing: 4) {
            HStack(spacing: 6) {
                name(index, struck: lost && side.isMine)
                if size != .brief, let seed = side.player?.seed {
                    Text(verbatim: "[\(seed)]").font(.footnote).foregroundStyle(.quiet).fixedSize()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if size != .brief { score(won: won, lost: lost) }
        }
        .lineLimit(size == .row && typeSize.isAccessibilitySize ? nil : 1)
        .minimumScaleFactor(size == .row ? 0.8 : 1)
        .fontWeight(won ? .semibold : .regular)
        .foregroundStyle(won || match.winner == nil && side.player != nil ? .white : .quiet)
        .padding(.leading, inset) // the last set leaves its own room on the other side
        .padding(.vertical, size == .row ? 0 : 3)
        .background { if side.isMine { RoundedRectangle(cornerRadius: 8).fill(.white.opacity(0.24)) } }
    }

    /// "🇪🇸 Alejandro Davidovich Fokina", "🇪🇸 A. Davidovich Fokina" or "🇪🇸 Davidovich Fokina"; or why there is no player.
    private func name(_ index: Int, struck: Bool) -> Text {
        guard let player = match.sides[index].player else { return Text(match.missing(index)) }
        let family = player.name.split(separator: " ").dropFirst().joined(separator: " ")
        let name = size == .row || family.isEmpty ? player.name : size == .card ? "\(player.name.prefix(1)). \(family)" : family
        return Text("\(player.flag.map { "\($0) " } ?? "")\(Text(name).strikethrough(struck))")
    }

    @ViewBuilder private func score(won: Bool, lost: Bool) -> some View {
        if won || lost, let result = match.match {
            HStack(spacing: 0) {
                if lost, let note = result.note { Text(note).font(.footnote).padding(.trailing, 6) }
                ForEach(Array(result.sets.enumerated()), id: \.offset) { _, set in
                    Text(set[won ? 0 : 1]).monospacedDigit().frame(width: setWidth, alignment: .leading)
                }
            }
            .fixedSize()
        }
    }
}

extension BracketMatch {
    /// Why a side has no player.
    fileprivate func missing(_ index: Int) -> LocalizedStringResource {
        if isBye { return index == 0 && sides[1].player == nil ? .drawUnknown : .drawBye }
        return match?.status == .done ? .drawUnknown : .matchTbd
    }

    /// "Live", or "30 Dec, 14:00", until it is played.
    fileprivate var when: String? {
        switch match?.status {
        case .live: String(localized: .matchLive)
        case .scheduled: match?.scheduledAt.map(formatMatchTime)
        default: nil
        }
    }

    /// What VoiceOver reads: "Jannik Sinner beat Alexei Popyrin 6-4 6-3".
    fileprivate var sentence: String {
        let names = (0...1).map { sides[$0].player?.name ?? String(localized: missing($0)) }
        let mine = sides.first(where: \.isMine)?.player?.name
        if isBye { return names.joined(separator: ", ") }
        if let winner {
            let result = [names[winner], String(localized: .matchBeat(opp: names[1 - winner])), match?.score].compactMap { $0 }.joined(separator: " ")
            return [result, mine.map { "\(String(localized: .tournamentMyPick)): \($0)" }].compactMap { $0 }.joined(separator: ". ")
        }
        return [
            "\(names[0]) \(String(localized: .matchVs(opp: names[1])))", when,
            mine.map { "\($0) \(String(localized: .bracketThroughPlanned))" },
        ].compactMap { $0 }.joined(separator: ", ")
    }
}

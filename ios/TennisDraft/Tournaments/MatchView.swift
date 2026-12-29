import SwiftUI

/// A match in a list: the two players with the games of each set, and on the side when it is played.
struct MatchRow: View {
    let match: BracketMatch
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        AdaptiveStack(spacing: Space.item) {
            VStack(alignment: .leading, spacing: 7) {
                MatchSide(match: match, index: 0, fullName: true)
                MatchSide(match: match, index: 1, fullName: true)
            }
            .frame(maxWidth: .infinity)
            if !typeSize.isAccessibilitySize { Rectangle().fill(.white.opacity(0.2)).frame(width: 1) }
            VStack(alignment: typeSize.isAccessibilitySize ? .leading : .center, spacing: 3) {
                ForEach(match.status, id: \.self) { Text($0) }
            }
            .font(.caption.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(match.winner == nil ? .white : .quiet)
            .frame(minWidth: 52)
        }
        .fixedSize(horizontal: false, vertical: true)
        .font(.subheadline)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(match.sentence)
    }
}

/// A match in the bracket: when it is played, then the two players. Flat, without a blur: the biggest draw has 127.
struct MatchCard: View {
    let match: BracketMatch

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(match.status.joined(separator: " · "))
                .font(.caption2.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.quiet)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.white.opacity(0.06))
            side(0)
            // A bye has one player.
            if !match.isBye {
                Rectangle().fill(.white.opacity(0.15)).frame(height: 1).padding(.horizontal, 8)
                side(1)
            }
        }
        .font(.caption)
        .lineLimit(1)
        .background(.white.opacity(0.12))
        .clipShape(.rect(cornerRadius: 12))
        .glassEdge(.rect(cornerRadius: 12))
        .overlay {
            if match.match == nil {
                RoundedRectangle(cornerRadius: 12).strokeBorder(.white.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [4]))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(match.sentence)
    }

    private func side(_ index: Int) -> some View {
        let shown = match.isBye ? match.sides.firstIndex { $0.player != nil } ?? 0 : index
        return MatchSide(match: match, index: shown, fullName: false)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background { if match.sides[shown].isMine { Color.white.opacity(0.17) } }
    }
}

/// One player of a match: the winner in bold, the loser dimmed, a "?" until he is known.
private struct MatchSide: View {
    let match: BracketMatch
    let index: Int
    /// "Alejandro Davidovich Fokina", or "Davidovich Fokina".
    let fullName: Bool
    @ScaledMetric(relativeTo: .caption) private var setWidth = 14
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let side = match.sides[index], won = match.winner == index, lost = match.winner != nil && !won
        AdaptiveStack(spacing: 4) {
            name(struck: lost && side.isMine).frame(maxWidth: .infinity, alignment: .leading)
            if won || lost, let sets = match.match?.sets, !sets.isEmpty {
                HStack(spacing: 0) {
                    ForEach(Array(sets.enumerated()), id: \.offset) { _, set in
                        Text(set[won ? 0 : 1]).monospacedDigit().fixedSize().frame(width: width(of: set), alignment: .leading)
                    }
                }
                .fixedSize()
            }
        }
        .fontWeight(won ? .bold : .regular)
        .foregroundStyle((lost || side.player == nil) && !side.isMine ? .quiet : .white)
    }

    /// The same for both players, so the sets line up; a tie-break past 9 points takes more room.
    private func width(of set: [String]) -> CGFloat {
        setWidth * (fullName ? 1.15 : 1) * (set.contains { $0.count > 2 } ? 1.4 : 1)
    }

    @ViewBuilder private func name(struck: Bool) -> some View {
        if let player = match.sides[index].player {
            let family = player.name.split(separator: " ").dropFirst().joined(separator: " ")
            let name = { (name: String) in Text("\(player.flag.map { "\($0) " } ?? "")\(Text(name).strikethrough(struck))") }
            let full = name(player.name), short = family.isEmpty ? full : name(family)
            let seed = Text(player.seed.map { "  [\($0)]" } ?? "").font(.caption2).foregroundStyle(.quiet)
            if !fullName {
                ViewThatFits(in: .horizontal) { // the seed goes first when there is no room for both
                    Text("\(short)\(seed)")
                    short.minimumScaleFactor(0.75)
                }
            } else if typeSize < .xxLarge {
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    ViewThatFits(in: .horizontal) {
                        full
                        if !family.isEmpty { name("\(player.name.prefix(1)). \(family)") }
                        short
                    }
                    .lineLimit(1)
                    seed.fixedSize()
                }
            } else {
                Text("\(full)\(seed)")
            }
        } else {
            HStack(spacing: 6) {
                Text(verbatim: "?").font(.caption2.bold()).padding(.horizontal, 5).background(.white.opacity(0.15), in: .capsule)
                Text(match.missing)
            }
        }
    }
}

extension BracketMatch {
    /// Why a side has no player.
    fileprivate var missing: LocalizedStringResource { match?.status == .done ? .drawUnknown : .matchTbd }

    /// "30 Dec" and "14:00", "Live", "6 Oct" and "ret.", or where the match stands without a date.
    fileprivate var status: [String] {
        if isBye { return [String(localized: .drawBye)] }
        guard let match else {
            return [sides.contains(where: \.isPredicted) ? String(localized: .drawPredicted) : String(localized: .commonDateTbd)]
        }
        if match.status == .live { return [String(localized: .matchLive)] }
        guard let date = match.scheduledAt else { return [match.note ?? String(localized: .commonDateTbd)] }
        return [formatMatchDay(date), match.status == .done ? match.note : formatMatchHour(date)].compactMap { $0 }
    }

    /// What VoiceOver reads: "Jannik Sinner beat Alexei Popyrin 6-4 6-3".
    fileprivate var sentence: String {
        let names = sides.map { $0.player?.name ?? String(localized: missing) }
        let mine = sides.first(where: \.isMine)?.player?.name
        if isBye { return "\(sides.compactMap(\.player?.name).first ?? names[0]), \(String(localized: .drawBye))" }
        if let winner {
            let result = [names[winner], String(localized: .matchBeat(opp: names[1 - winner])), match?.score].compactMap { $0 }.joined(separator: " ")
            return [result, mine.map { "\(String(localized: .tournamentMyPick)): \($0)" }].compactMap { $0 }.joined(separator: ". ")
        }
        return [
            "\(names[0]) \(String(localized: .matchVs(opp: names[1])))", status.joined(separator: ", "),
            mine.map { "\($0) \(String(localized: .bracketThroughPlanned))" },
        ].compactMap { $0 }.joined(separator: ", ")
    }
}

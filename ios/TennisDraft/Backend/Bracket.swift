import Foundation

// The draw as a bracket: `myPath` and `inPlayFrom` in src/pages/Tournament.tsx, and src/components/court/Bracket.tsx.

/// One match of the bracket, or its place while it is not known yet.
struct BracketMatch: Identifiable, Equatable {
    struct Side: Equatable {
        /// nil: not known yet, not in our list of players, or the empty side of a bye.
        var player: Player?
        /// He is only here because I picked him: no result says so yet.
        var isPredicted = false
        /// I need him to win this match.
        var isMine = false
    }

    let round: Round
    /// 1 is the top of the draw.
    let position: Int
    /// nil when it is not scheduled yet.
    let match: Match?
    /// The two players, the one from the upper match first.
    let sides: [Side]

    var id: String { "\(round.id):\(position)" }
    var isBye: Bool { match?.isBye == true }
    var isKnown: Bool { sides.contains { $0.player != nil } }

    /// The side that won, once played. A winner who is not in our list of players has no id: he is the side without a player.
    var winner: Int? {
        guard let match, match.status == .done, !isBye else { return nil }
        return sides.firstIndex { $0.player?.id == match.winnerID }
    }

    /// Who comes to the next match: the winner, the player with the bye, or the one I need to win.
    fileprivate var next: Side {
        if let winner { return Side(player: sides[winner].player) }
        if isBye { return Side(player: sides.compactMap(\.player).first) }
        let mine = sides.first(where: \.isMine)?.player
        return Side(player: mine, isPredicted: mine != nil)
    }
}

extension Match {
    /// The games of each set, the winner's first: "6-4 6-7(5)" is [["6", "4"], ["6⁵", "7"]].
    var sets: [[String]] {
        parts.compactMap { part in
            guard let set = part.wholeMatch(of: /(\d+)-(\d+)(?:\((\d+)\))?/)?.output else { return nil }
            let small = (set.3 ?? "").map { String("⁰¹²³⁴⁵⁶⁷⁸⁹".dropFirst($0.wholeNumberValue ?? 0).prefix(1)) }.joined()
            let wonSet = Int(set.1) ?? 0 > Int(set.2) ?? 0
            return [set.1 + (wonSet ? "" : small), set.2 + (wonSet ? small : "")]
        }
    }

    /// How the loser stopped: "ret.", "w/o".
    var note: String? { parts.first { $0.wholeMatch(of: /\d+-\d+.*/) == nil } }

    private var parts: [String] { isBye ? [] : score?.split(separator: " ").map(String.init) ?? [] }
}

extension TournamentDetail {
    /// The round being played: the first one with a match still to come. nil once the tournament is over.
    var roundInPlay: Round? {
        rounds.first { round in
            let inRound = matches.filter { $0.roundID == round.id }
            return inRound.isEmpty || inRound.contains { $0.status != .done }
        }
    }

    /// The matches my picks need to win, by round, then position: a player picked for a round wins every match up to it.
    /// It stops where he lost, or where I was eliminated.
    var myPath: [UUID: [Int: UUID]] {
        var path: [UUID: [Int: UUID]] = [:]
        for picked in rounds where picked.idx <= me?.status?.eliminatedRound ?? .max {
            guard let player = pick(in: picked), let slot = draw.slots[player.id] else { continue }
            let last = min(picked.idx, draw.lostRound[player.id] ?? .max)
            for round in rounds where round.idx >= slot.round && round.idx <= last {
                path[round.id, default: [:]][slot.position(in: round.idx)] = player.id
            }
        }
        return path
    }

    /// Every match of every round, from the top of the draw. A place without a match, or without its players, is filled
    /// with the winners of the two matches before it; `withMyPicks`, also with the players I need there.
    func bracket(withMyPicks: Bool) -> [[BracketMatch]] {
        let path = withMyPicks ? myPath : [:]
        let drawn = drawnMatches
        var columns: [[BracketMatch]] = []
        for (index, round) in rounds.enumerated() {
            let before = columns.last
            columns.append((1...(1 << (rounds.count - 1 - index))).map { position in
                let match = drawn[round.id]?[position]
                let fed = before.map { [$0[2 * position - 2].next, $0[2 * position - 1].next] } ?? [.init(), .init()]
                var sides = match.map { [$0.player1ID, $0.player2ID].map { BracketMatch.Side(player: $0.flatMap { draw.players[$0] }) } } ?? fed
                // The database does not say which player comes from which match.
                if zip(sides, fed.reversed()).contains(where: { $0.player != nil && $0.player == $1.player }) { sides.reverse() }
                for i in 0...1 {
                    if sides[i].player == nil, match?.status != .done, fed[i].player != sides[1 - i].player { sides[i] = fed[i] }
                    sides[i].isMine = sides[i].player != nil && sides[i].player?.id == path[round.id]?[position]
                }
                return BracketMatch(round: round, position: position, match: match, sides: sides)
            })
        }
        return columns
    }

    /// The matches by round, then position. Some draws leave the byes of round 1 out: they are added.
    private var drawnMatches: [UUID: [Int: Match]] {
        var drawn: [UUID: [Int: Match]] = [:]
        for match in matches {
            if let position = match.position { drawn[match.roundID, default: [:]][position] = match }
        }
        guard rounds.count > 1 else { return drawn }
        let first = rounds[0], second = rounds[1]
        for (position, match) in drawn[second.id] ?? [:] {
            let empty = [2 * position - 1, 2 * position].filter { drawn[first.id]?[$0] == nil }
            let rested = match.playerIDs.filter { draw.slots[$0]?.round == second.idx }
            for (place, player) in zip(empty, rested) {
                drawn[first.id, default: [:]][place] = Match(
                    id: UUID(), roundID: first.id, player1ID: player, player2ID: nil, winnerID: player, scheduledAt: nil,
                    score: "bye", status: .done, position: place
                )
            }
        }
        return drawn
    }
}

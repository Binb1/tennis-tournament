import Foundation
import Testing
@testable import TennisDraft

/// The pick rules (Backend/PickRules.swift) and the bracket on a draw of eight: 1 v 2, 3 v 4, 5 v 6, 7 v 8, then semi-finals and final.
@MainActor struct PickRulesTests {
    @Test func everyoneInTheDrawCanBePicked() {
        let open = Pool().detail
        #expect(open.choices(for: round(1), now: now).allSatisfy { $0.block == nil && $0.effects.isEmpty })
        #expect(open.openRounds(now: now).map(\.idx) == [1, 2, 3])
    }

    @Test func aPlayerWhoLostIsOut() {
        let pool = Pool(locked: 1, lost: [2: 1])
        #expect(pool.block(2, in: 2) == .out(in: round(1, locked: 1)))
        #expect(pool.block(1, in: 2) == nil)
    }

    @Test func aPlayerMissingFromThePublishedDrawHasWithdrawn() {
        #expect(Pool(extra: 9).block(9, in: 1) == .withdrawn)
        #expect(Pool(extra: 9, matches: []).block(9, in: 1) == nil)
    }

    @Test func aByeCannotBePickedInThatRound() {
        let bye = Pool(matches: [match(1, 1, 1, nil, score: "bye")] + draw.dropFirst())
        #expect(bye.block(1, in: 1) == .bye(in: round(1)))
        #expect(bye.block(1, in: 2) == nil)
        // No row for the bye itself: his first match is in round 2.
        let later = Pool(matches: draw.dropFirst() + [match(2, 1, 1, nil)])
        #expect(later.block(1, in: 1) == .bye(in: round(1)))
    }

    @Test func aPlayerUsedInALockedRoundIsGone() {
        #expect(Pool(locked: 1, picks: [1: 1]).block(1, in: 2) == .used(in: round(1, locked: 1)))
    }

    @Test func aPlayerPlannedInAnOpenRoundMoves() {
        #expect(Pool(picks: [3: 1]).choice(1, in: 1).effects == [.moves(from: round(3))])
    }

    @Test func aLaterPickMetOnTheWayIsRemoved() {
        // 1 and 3 meet in the semi-finals: 3 cannot win the final if 1 wins his semi-final.
        #expect(Pool(picks: [3: 3]).choice(1, in: 2).effects == [.removes(pick(3, 3))])
        // Winning round 1 only does not stop 3.
        #expect(Pool(picks: [3: 3]).choice(1, in: 1).effects.isEmpty)
        // Opponents in round 1 always clash; the other half of the draw is only met in the final.
        #expect(Pool(picks: [2: 2]).choice(1, in: 1).effects == [.removes(pick(2, 2))])
        #expect(Pool(picks: [3: 5]).choice(1, in: 2).effects.isEmpty)
    }

    @Test func anEarlierOpenPickMetOnTheWayStaysAndIsFlagged() {
        let pool = Pool(picks: [2: 3])
        #expect(pool.choice(1, in: 3).effects == [.meets(pick(3, 2))])
        #expect(pool.detail.earlierClash(player(1), in: round(3)) == pick(3, 2))
    }

    @Test func aPickOfALockedRoundMetOnTheWayBlocks() {
        // Round 1 is locked on 1, still in play: his opponent 2 cannot win round 2 as well.
        #expect(Pool(locked: 1, picks: [1: 1]).block(2, in: 2) == .meets(pick(1, 1, locked: 1)))
        #expect(Pool(locked: 1, picks: [1: 1]).block(3, in: 2) == nil)
    }

    @Test func theRunSaysHowEachRoundWent() {
        let run = { (pool: Pool) in pool.detail.run(now: now).map(\.state) }
        #expect(run(Pool(locked: 1, picks: [1: 1])) == [.inPlay, .open, .open])
        #expect(run(Pool(locked: 1, won: [1: 1], picks: [1: 1])) == [.won, .open, .open])
        #expect(run(Pool(locked: 1, picks: [:], waived: [1])) == [.waived, .open, .open])
        #expect(run(Pool(locked: 1, out: 1)) == [.missed])
        #expect(run(Pool(locked: 1, lost: [1: 1], picks: [1: 1], out: 1)) == [.lost])
        // Planned for round 2, he lost in round 1: he never plays it.
        #expect(run(Pool(locked: 2, won: [3: 1], lost: [1: 1], picks: [1: 3, 2: 1], out: 2)) == [.won, .lost])
    }

    @Test func aPlannedPlayerAlreadyOutIsFlagged() {
        #expect(Pool(locked: 1, lost: [2: 1], picks: [1: 1, 2: 2]).detail.staleRounds(now: now).map(\.idx) == [2])
    }

    @Test func nothingIsOpenOnceEliminatedOrFinished() {
        #expect(Pool(locked: 1, out: 1).detail.openRounds(now: now).isEmpty)
        #expect(Pool(status: .finished).detail.openRounds(now: now).isEmpty)
        #expect(Pool(joined: false).detail.openRounds(now: now).isEmpty)
    }

    @Test func theChampionPredictionClosesWithRoundOne() {
        #expect(Pool().detail.championOpen(now: now))
        #expect(!Pool(locked: 1).detail.championOpen(now: now))
        #expect(Pool(locked: 1, champion: 1).detail.championResult == nil)
        #expect(Pool(locked: 1, lost: [1: 1], champion: 1).detail.championResult == "lost")
        #expect(Pool(locked: 3, won: [1: 3], champion: 1).detail.championResult == "won")
        #expect(Pool(locked: 3, won: [5: 3], champion: 1).detail.championResult == "lost")
    }

    // MARK: The bracket (Backend/Bracket.swift)

    @Test func myPickOfAnOpenRoundIsOpenInTheLeaderboardUntilItLocks() {
        let mine = Leaderboard.Entry(
            id: entryID, userID: nil, name: "Me", alive: true, survived: 0, eliminatedRound: nil,
            picks: [uuid(4, 1): uuid(3, 3)], waived: [], champion: nil
        )
        let detail = Pool().detail, lock = round(1).locksAt
        let open = detail.run(of: mine, now: lock - 1), locked = detail.run(of: mine, now: lock)
        #expect(open.map(\.state) == [.open] && open[0].player == player(3))
        #expect(open[0].word == String(localized: .tournamentChipPending).firstCapitalized)
        #expect(locked.map(\.state) == [.inPlay, .open] && locked[0].player == player(3) && locked[1].player == nil)
    }

    /// The bracket as numbers: each round's matches, 0 for a side not known yet.
    private func numbers(_ pool: Pool, myPicks: Bool = true) -> [[[Int]]] {
        pool.detail.bracket(withMyPicks: myPicks).map { $0.map { $0.sides.map { $0.player?.seed ?? 0 } } }
    }

    @Test func aPickGoesThroughTheDrawUpToItsRound() {
        // 5 wins the final: he takes slot 3, then 2, then 1. 1 wins round 1 only, so he is still shown in round 2.
        let pool = Pool(picks: [1: 1, 3: 5])
        #expect(numbers(pool) == [[[1, 2], [3, 4], [5, 6], [7, 8]], [[1, 0], [5, 0]], [[0, 5]]])
        #expect(pool.detail.bracket(withMyPicks: true).map { $0.count { $0.sides.contains(where: \.isMine) } } == [2, 1, 1])
        #expect(numbers(pool, myPicks: false) == [[[1, 2], [3, 4], [5, 6], [7, 8]], [[0, 0], [0, 0]], [[0, 0]]])
    }

    @Test func myPathStopsWhereThePlayerLostOrWhereIAmOut() {
        #expect(Pool(locked: 1, lost: [5: 1], picks: [3: 5]).detail.myPath.keys.count == 1)
        #expect(Pool(locked: 2, picks: [1: 1, 3: 5], out: 2).detail.myPath == [uuid(4, 1): [1: uuid(3, 1)]])
    }

    @Test func aRealWinnerReplacesMyPrediction() {
        let played = Pool(matches: [match(1, 1, 1, 2, score: "6-4 6-7(5) 6-0", winner: 2)] + draw.dropFirst(), picks: [2: 3])
        #expect(numbers(played)[1] == [[2, 3], [0, 0]])
        #expect(played.detail.bracket(withMyPicks: true)[0][0].winner == 1)
        #expect(played.detail.matches[0].sets == [["6", "4"], ["6⁵", "7"], ["6", "0"]])
        #expect(played.detail.roundInPlay == round(1))
    }

    @Test func aByeLeftOutOfRoundOneIsShown() {
        // Round 2 lists 4 first, then 1: 1 comes from the upper side all the same.
        let bye = Pool(matches: draw.dropFirst() + [match(2, 1, 4, 1)])
        #expect(numbers(bye)[0][0] == [1, 0])
        #expect(bye.detail.bracket(withMyPicks: false)[0][0].isBye)
        #expect(numbers(bye)[1][0] == [1, 4])
    }
}

// MARK: The draw of eight

private let now = Date(timeIntervalSince1970: 1_800_000_000)
private let tournamentID = uuid(1, 0), entryID = uuid(2, 0)

private func uuid(_ kind: Int, _ n: Int) -> UUID { UUID(uuidString: String(format: "%08d-0000-0000-0000-%012d", kind, n))! }

private func player(_ n: Int) -> Player { Player(id: uuid(3, n), name: "Player \(n)", seed: n, country: nil, ranking: n) }

private func round(_ idx: Int, locked: Int = 0) -> Round {
    Round(id: uuid(4, idx), tournamentID: tournamentID, idx: idx, name: "R\(idx)",
          locksAt: now + TimeInterval((idx - locked) * 86400) - 3600)
}

private func pick(_ n: Int, _ idx: Int, locked: Int = 0) -> TournamentDetail.MyPick {
    .init(round: round(idx, locked: locked), player: player(n))
}

private func match(_ idx: Int, _ position: Int, _ a: Int, _ b: Int?, score: String? = nil, winner: Int? = nil) -> Match {
    Match(id: uuid(50 + idx, position), roundID: uuid(4, idx), player1ID: uuid(3, a), player2ID: b.map { uuid(3, $0) },
          winnerID: winner.map { uuid(3, $0) }, scheduledAt: nil, score: score, status: score == nil ? .scheduled : .done, position: position)
}

private let draw = [match(1, 1, 1, 2), match(1, 2, 3, 4), match(1, 3, 5, 6), match(1, 4, 7, 8)]

/// A tournament where the first `locked` rounds are locked. Players and rounds are given by number: `won: [1: 2]` is
/// "player 1 won round 2", `picks: [2: 1]` is "round 2, player 1".
private struct Pool {
    var status = TournamentStatus.live
    var locked = 0
    var extra: Int?
    var matches: [Match] = draw
    var won: [Int: Int] = [:]
    var lost: [Int: Int] = [:]
    var picks: [Int: Int] = [:]
    var waived: [Int] = []
    var out: Int?
    var champion: Int?
    var joined = true

    @MainActor var detail: TournamentDetail {
        func results(_ list: [Int: Int], _ result: String) -> [PlayerResult] {
            list.map { PlayerResult(playerID: uuid(3, $0.key), roundID: uuid(4, $0.value), result: result) }
        }
        return TournamentDetail(
            tournament: Tournament(
                id: tournamentID, name: "Test", tour: "ATP", drawSize: 8, status: status, startsAt: now, theme: nil,
                lateJoin: true, test: true, category: .atp250, country: nil, players: []
            ),
            rounds: (1...3).map { round($0, locked: locked) },
            players: (Array(1...8) + (extra.map { [$0] } ?? [])).map(player),
            results: results(won, "won") + results(lost, "lost"),
            matches: matches,
            me: joined ? .init(
                entryID: entryID,
                status: EntryStatus(entryID: entryID, tournamentID: tournamentID, alive: out == nil, eliminatedRound: out),
                picks: Dictionary(uniqueKeysWithValues: picks.map { (uuid(4, $0.key), uuid(3, $0.value)) }),
                waived: Set(waived.map { uuid(4, $0) }), champion: champion.map { uuid(3, $0) }
            ) : nil
        )
    }

    @MainActor func choice(_ n: Int, in idx: Int) -> TournamentDetail.Choice {
        detail.choice(player(n), in: round(idx, locked: locked), now: now)
    }

    @MainActor func block(_ n: Int, in idx: Int) -> TournamentDetail.Block? { choice(n, in: idx).block }
}

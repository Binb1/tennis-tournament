import Foundation

// The rules of the picks: `derive` and PlayerPicker's `reason` in src/pages/Tournament.tsx. No network here. The database
// (RPC make_pick) has the last word; this only explains, before a tap, what it will accept and what the choice changes.

/// What the rules look up about a draw, worked out once from the players, results and matches.
struct Draw {
    let players: [UUID: Player]
    /// The first round each player lost. 0: withdrawn before round 1 (the draw is out and he is in none of its matches).
    let lostRound: [UUID: Int]
    /// Results by round, then player.
    fileprivate let results: [UUID: [UUID: String]]
    /// Matches by round, then player.
    fileprivate let matches: [UUID: [UUID: Match]]
    /// Each player's first place in the bracket.
    let slots: [UUID: Slot]
    /// The round of each player's first real match (a bye is not one).
    fileprivate let firstMatch: [UUID: Int]

    struct Slot {
        let round: Int
        let position: Int

        /// Where the winner of this slot stands in a later round: slots 2p-1 and 2p feed slot p.
        func position(in later: Int) -> Int { (position - 1) >> (later - round) + 1 }
    }

    init(rounds: [Round], players: [Player], results: [PlayerResult], matches: [Match]) {
        let idx = Dictionary(uniqueKeysWithValues: rounds.map { ($0.id, $0.idx) })
        var lost: [UUID: Int] = [:]
        var resultOf: [UUID: [UUID: String]] = [:]
        for r in results {
            resultOf[r.roundID, default: [:]][r.playerID] = r.result
            if r.result == "lost", let i = idx[r.roundID] { lost[r.playerID] = min(i, lost[r.playerID] ?? i) }
        }
        var matchOf: [UUID: [UUID: Match]] = [:]
        var slots: [UUID: Slot] = [:]
        var first: [UUID: Int] = [:]
        for match in matches {
            guard let i = idx[match.roundID] else { continue }
            for player in match.playerIDs {
                matchOf[match.roundID, default: [:]][player] = match
                if let position = match.position, i < slots[player]?.round ?? .max { slots[player] = Slot(round: i, position: position) }
                if !match.isBye { first[player] = min(i, first[player] ?? i) }
            }
        }
        if !matches.isEmpty {
            let drawn = Set(matches.flatMap(\.playerIDs))
            for player in players where !drawn.contains(player.id) && lost[player.id] == nil { lost[player.id] = 0 }
        }
        self.players = Dictionary(uniqueKeysWithValues: players.map { ($0.id, $0) })
        self.results = resultOf
        self.matches = matchOf
        self.slots = slots
        lostRound = lost
        firstMatch = first
    }
}

extension TournamentDetail {
    /// A pick of mine: a player, in a round.
    struct MyPick: Hashable {
        let round: Round
        let player: Player
    }

    /// One round of my run.
    struct Step: Identifiable {
        enum State { case won, lost, inPlay, missed, waived, open }
        let round: Round
        let state: State
        let player: Player?
        var id: UUID { round.id }
    }

    /// Why a player cannot be picked for a round.
    enum Block: Hashable {
        case withdrawn
        case out(in: Round)
        case bye(in: Round)
        /// Already played in a round that is locked.
        case used(in: Round)
        /// Meets a pick of a locked round: both cannot win.
        case meets(MyPick)
    }

    /// What picking a player does to my other open rounds.
    enum Effect: Hashable {
        /// He was planned there: he moves here, and that round is to pick again.
        case moves(from: Round)
        /// A later pick he meets on the way: it is removed.
        case removes(MyPick)
        /// An earlier pick he meets on the way: it stays, and one of the two is sure to lose.
        case meets(MyPick)
    }

    struct Choice: Identifiable, Hashable {
        let player: Player
        var block: Block?
        var effects: [Effect] = []
        var id: UUID { player.id }
    }

    // MARK: Where I stand

    var alive: Bool { me?.status?.alive ?? true }
    /// Every round survived, the final included.
    var won: Bool { me != nil && tournament.status == .finished && alive }
    var eliminatedRound: Round? { me?.status?.eliminatedRound.flatMap { idx in rounds.first { $0.idx == idx } } }

    func pick(in round: Round) -> Player? { me?.picks[round.id].flatMap { draw.players[$0] } }

    /// The rounds I can still pick for, the current one first.
    func openRounds(now: Date) -> [Round] {
        guard me != nil, alive, tournament.status == .registration || tournament.status == .live else { return [] }
        return rounds.filter { $0.locksAt > now }
    }

    /// My run: how each locked round went, up to my elimination, then the open rounds.
    func run(now: Date) -> [Step] {
        guard let me else { return [] }
        let out = me.status?.eliminatedRound ?? .max
        return (rounds.filter { $0.locksAt <= now && $0.idx <= out } + openRounds(now: now))
            .map { step($0, player: pick(in: $0), waived: me.waived, now: now) }
    }

    /// How a round went with this player picked, or without a pick. Until it locks it is open, picked or not.
    func step(_ round: Round, player: Player?, waived: Set<UUID>, now: Date) -> Step {
        guard round.locksAt <= now else { return Step(round: round, state: .open, player: player) }
        guard let player else { return Step(round: round, state: waived.contains(round.id) ? .waived : .missed, player: nil) }
        let result = result(of: player, in: round)
        return Step(round: round, state: result == "won" ? .won : result == "lost" ? .lost : .inPlay, player: player)
    }

    /// A player who lost in an earlier round never plays this one: a pick on him is lost.
    func result(of player: Player, in round: Round) -> String? {
        draw.results[round.id]?[player.id] ?? (draw.lostRound[player.id] ?? .max < round.idx ? "lost" : nil)
    }

    /// Open rounds whose planned player is already out: a sure loss, unless changed before the lock.
    func staleRounds(now: Date) -> [Round] {
        openRounds(now: now).filter { round in pick(in: round).map { draw.lostRound[$0.id] != nil } ?? false }
    }

    func match(of player: Player, in round: Round) -> Match? { draw.matches[round.id]?[player.id] }

    /// Season points for winning a round.
    func points(for round: Round) -> Int {
        tournament.category.roundPoints(idx: round.idx, lastIdx: rounds.last?.idx ?? round.idx)
    }

    // MARK: Who I can pick

    /// The round where two players would face each other, if both keep winning. nil when unknown.
    func meetingRound(_ a: Player, _ b: Player) -> Int? {
        guard let a = draw.slots[a.id], let b = draw.slots[b.id], let last = rounds.last?.idx,
              max(a.round, b.round) <= last else { return nil }
        return (max(a.round, b.round)...last).first { a.position(in: $0) == b.position(in: $0) }
    }

    private func otherPicks(than round: Round) -> [MyPick] {
        rounds.compactMap { other in
            other.id == round.id ? nil : pick(in: other).map { MyPick(round: other, player: $0) }
        }
    }

    /// My picks in other rounds that cannot win along with this one: the two players meet before both rounds are won.
    private func clashes(_ player: Player, in round: Round) -> [MyPick] {
        otherPicks(than: round).filter { other in
            other.player.id != player.id && meetingRound(player, other.player) ?? .max <= min(round.idx, other.round.idx)
        }
    }

    /// The earlier pick that a planned pick cannot win along with.
    func earlierClash(_ player: Player, in round: Round) -> MyPick? {
        clashes(player, in: round).first { $0.round.idx < round.idx }
    }

    func choice(_ player: Player, in round: Round, now: Date) -> Choice {
        func locked(_ round: Round) -> Bool { round.locksAt <= now }

        if let lost = draw.lostRound[player.id] {
            return Choice(player: player, block: rounds.first { $0.idx == lost }.map { .out(in: $0) } ?? .withdrawn)
        }
        if draw.matches[round.id]?[player.id]?.isBye == true || draw.firstMatch[player.id] ?? 0 > round.idx {
            return Choice(player: player, block: .bye(in: round))
        }
        let used = otherPicks(than: round).first { $0.player.id == player.id }?.round
        if let used, locked(used) { return Choice(player: player, block: .used(in: used)) }
        let clashes = clashes(player, in: round)
        if let sure = clashes.first(where: { locked($0.round) }) { return Choice(player: player, block: .meets(sure)) }
        return Choice(
            player: player,
            effects: (used.map { [.moves(from: $0)] } ?? [])
                + clashes.map { $0.round.idx > round.idx ? .removes($0) : .meets($0) }
        )
    }

    /// Everyone in the draw for a round, best seeds first.
    func choices(for round: Round, now: Date) -> [Choice] { seeded.map { choice($0, in: round, now: now) } }

    private var seeded: [Player] {
        players.sorted { a, b in
            let (x, y) = (a.seed ?? .max, b.seed ?? .max)
            return x == y ? a.name.localizedCompare(b.name) == .orderedAscending : x < y
        }
    }

    // MARK: The champion prediction

    /// Open until round 1 locks, once there are players.
    func championOpen(now: Date) -> Bool {
        guard me != nil, !players.isEmpty, tournament.status == .registration || tournament.status == .live,
              let first = rounds.first(where: { $0.idx == 1 }) else { return false }
        return first.locksAt > now
    }

    var champion: Player? { me?.champion.flatMap { draw.players[$0] } }

    /// Players still in the tournament, best seeds first.
    var championChoices: [Player] { seeded.filter { draw.lostRound[$0.id] == nil } }

    /// How my prediction went: right once the final is won, wrong as soon as the player loses. nil: not known yet.
    var championResult: String? { champion.flatMap { championResult($0) } }

    /// The same for anyone's prediction.
    func championResult(_ champion: Player) -> String? {
        guard let final = rounds.last else { return nil }
        if let winner = draw.results[final.id]?.first(where: { $0.value == "won" })?.key {
            return winner == champion.id ? "won" : "lost"
        }
        return draw.lostRound[champion.id] == nil ? nil : "lost"
    }
}

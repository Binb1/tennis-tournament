import SwiftUI

/// What a card has to say, worked out once.
struct CardFacts {
    enum Moment { case ahead, join, toPick(Round), picked(Round), inPlay, through, out, won, live, finished }

    let tournament: Tournament
    let moment: Moment
    /// My latest pick.
    let last: LastPick?
    let now: Date
    let mood: ArenaMood

    init(_ tournament: Tournament, list: TournamentList, now: Date, toPick: Round? = nil) {
        let me = list.mine[tournament.id], last = me.flatMap { list.lastPicks[$0.entryID] }
        self.tournament = tournament
        self.now = now
        self.last = last
        mood = list.mood(of: tournament)
        moment = if let toPick { .toPick(toPick) }
            else if let me {
                if !me.alive { .out }
                else if tournament.status == .finished { .won }
                else if last?.result == "won" { .through }
                else if let open = list.openRound[tournament.id], last?.roundID == open.id { .picked(open) }
                else if last != nil { .inPlay }
                else { tournament.status == .live ? .live : .ahead }
            }
            else if tournament.status == .registration { tournament.hasDraw ? .join : .ahead }
            else { tournament.status == .finished ? .finished : .live }
    }

    var name: String { tournament.shortName }
    var category: String { tournament.test ? String(localized: .tournamentsTest) : tournament.category.label }

    /// Where I stand, in a word or two; nil when only the date matters.
    var status: String? {
        switch moment {
        case .ahead: nil
        case .join: String(localized: .tournamentJoin)
        case .toPick: String(localized: .pickPlayer)
        case .picked(let round): String(localized: .tournamentRunLocksIn(left: left(round)))
        case .inPlay, .live: String(localized: .commonStatusLive)
        case .through: String(localized: .shellResultWon)
        case .out: String(localized: .tournamentsStateOut)
        case .won: String(localized: .tournamentsStateWinner)
        case .finished: String(localized: .commonStatusFinished)
        }
    }

    /// My player; or that there was none.
    var player: String? {
        switch moment {
        case .toPick, .join, .ahead: nil
        case .out: last?.player ?? String(localized: .tournamentsNoPickAtLock)
        default: last?.player
        }
    }

    func left(_ round: Round) -> String { formatLeft(round.locksAt.timeIntervalSince(now)) }

    /// "17h" and "26min": the first one is written big.
    func leftInTwo(_ round: Round) -> (big: String, small: String) {
        let words = left(round).split(separator: "\u{a0}").map(String.init)
        guard words.first?.first?.isNumber == true else { return ("0", "min") }
        // "17h 26min" in English, "17 h 26 min" in French.
        let second = words.dropFirst().firstIndex { $0.first?.isNumber == true } ?? words.count
        return (words[..<second].joined(separator: "\u{200a}"), words[second...].joined(separator: "\u{a0}"))
    }

    /// For VoiceOver: whole words, and no flag.
    var spoken: String {
        let day = tournament.startsAt?.formatted(.dateTime.day().month(.wide))
        var parts = [name, category, day, status]
        if case .toPick(let round) = moment { parts += [roundName(round.name), String(localized: .tournamentRunLocksIn(left: left(round)))] }
        else { parts += [player, player == nil ? nil : last.map { roundName($0.roundName) }] }
        return parts.compactMap { $0 }.joined(separator: ", ")
    }
}

// MARK: - Its words on the card

extension CardFacts {
    var isToDo: Bool { switch moment { case .toPick, .join: true; default: false } }

    /// The time left to pick, the round where I am, or the day it starts.
    var figure: (big: String, small: String?) {
        let day = tournament.startsAt?.formatted(.dateTime.day(.defaultDigits)) ?? "–"
        let month = tournament.startsAt?.formatted(.dateTime.month(.abbreviated)).replacing(".", with: "")
        switch moment {
        case .toPick(let round):
            let left = leftInTwo(round).big, number = left.prefix { $0.isNumber }
            return (String(number), left.dropFirst(number.count).trimmingCharacters(in: .whitespaces))
        case .ahead, .join, .finished: return (day, month)
        default: return last.map { (roundShort($0.roundName), nil) } ?? (day, month)
        }
    }

    /// Under the name.
    var line: String {
        if case .toPick(let round) = moment { return "\(status ?? "") · \(roundName(round.name))" }
        return [player, status].compactMap { $0 }.joined(separator: " · ")
    }

    /// The same with only the first letter of his first name.
    var shortestLine: String {
        guard let player, let space = player.firstIndex(of: " ") else { return shortLine }
        return shortLine.replacing(player, with: "\(player.prefix(1)).\(player[space...])")
    }

    /// My player and the time left before the lock, without the words.
    var shortLine: String {
        if case .picked(let round) = moment, let player { return "\(player) · \(left(round))" }
        return player ?? line
    }
}

// MARK: - The mood of its stadium

struct ArenaMood: Hashable {
    /// The crowd is there, in the light: it is being played, or I won it.
    var full: Bool
    /// The lights are down: I am out, or it is finished.
    var dark: Bool

    private static let key = "cards.moods"

    /// As last seen on this phone: a card that comes on screen starts from there, and moves to how it is now.
    static func seen(_ id: UUID) -> ArenaMood? {
        (UserDefaults.standard.dictionary(forKey: key)?[id.uuidString] as? Int).map { ArenaMood(full: $0 & 1 > 0, dark: $0 & 2 > 0) }
    }

    func remember(_ id: UUID) {
        var all = UserDefaults.standard.dictionary(forKey: Self.key) ?? [:]
        let value = (full ? 1 : 0) + (dark ? 2 : 0)
        if all[id.uuidString] as? Int == value { return }
        all[id.uuidString] = value
        UserDefaults.standard.set(all, forKey: Self.key)
    }
}

extension TournamentList {
    func mood(of tournament: Tournament) -> ArenaMood {
        let me = mine[tournament.id], finished = tournament.status == .finished
        return ArenaMood(full: isLive(tournament) || finished && me?.alive == true, dark: me.map { !$0.alive } ?? finished)
    }
}

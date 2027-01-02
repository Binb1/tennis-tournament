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
    let joined, isLive: Bool

    init(_ tournament: Tournament, list: TournamentList, now: Date, toPick: Round? = nil) {
        let me = list.mine[tournament.id]
        var last = me.flatMap { list.lastPicks[$0.entryID] }
        // Out in a round where I picked nobody: an earlier player of mine has nothing to do with it.
        if let me, !me.alive, list.picksKnown, last?.roundIdx != me.eliminatedRound { last = nil }
        self.tournament = tournament
        self.now = now
        self.last = last
        mood = list.mood(of: tournament)
        joined = me != nil
        isLive = list.isLive(tournament)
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

    /// How far its first day is: "in 4 days". nil without a date, or once it is past.
    var when: String? { tournament.startsAt.flatMap { whenWords($0, now: now) } }

    /// Where I stand, in a word or two; nil when only the date matters.
    var status: String? {
        switch moment {
        case .ahead, .join: nil
        case .toPick: String(localized: .pickPlayer)
        case .picked(let round): String(localized: .tournamentRunLocksIn(left: left(round)))
        case .inPlay, .live: String(localized: .commonStatusLive)
        case .through: String(localized: .shellResultWon)
        case .out: String(localized: .tournamentsStateOut)
        case .won: String(localized: .tournamentsStateWinner)
        case .finished: String(localized: .commonStatusFinished)
        }
    }

    /// What there is to do, in a word or two.
    var toDo: LocalizedStringResource? {
        switch moment {
        case .toPick: .pickPlayer
        case .join: .tournamentsJoin
        default: nil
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

    /// For VoiceOver: whole words, and no flag.
    var spoken: String {
        let day = tournament.startsAt?.formatted(.dateTime.day().month(.wide))
        var parts = [name, category, day, when, joined ? String(localized: .tournamentsStateJoined) : nil, status]
        if case .toPick(let round) = moment { parts += [roundName(round.name), String(localized: .tournamentRunLocksIn(left: left(round)))] }
        else { parts += [player, player == nil ? nil : last.map { roundName($0.roundName) }] }
        return parts.compactMap { $0 }.joined(separator: ", ")
    }
}

// MARK: - Its words on the card

extension CardFacts {
    /// The round where I am, or the day it starts.
    var figure: (big: String, small: String?) {
        let day = tournament.startsAt?.formatted(.dateTime.day(.defaultDigits)) ?? "–"
        let month = tournament.startsAt?.formatted(.dateTime.month(.abbreviated)).replacing(".", with: "")
        switch moment {
        case .toPick, .ahead, .join, .finished: return (day, month)
        case .picked where !isLive: return (day, month)
        default: return last.map { (roundShort($0.roundName), nil) } ?? (day, month)
        }
    }

    /// Under the name, the longest first: the first one that fits is shown. My player and where he is, else when it starts;
    /// a tick says "Joined" where the word has no room.
    var lines: [Text] {
        if let player {
            var short = player, state = status
            if let space = player.firstIndex(of: " "), last != nil { short = "\(player.prefix(1)).\(player[space...])" }
            if case .picked = moment, !isLive { state = when }
            return [[player, state], [short, state], [player], [short]].map { Text($0.compactMap { $0 }.joined(separator: " · ")) }
        }
        let tick = Text(Image(systemName: "checkmark.circle.fill")), word = String(localized: .tournamentsStateJoined)
        if isLive { return joined ? [Text(word), tick] : [] }
        if toDo == nil, let status { return [Text(status)] }
        // Sign-ups can still be open once it has begun.
        guard let when else { return [Text(joined ? word : tournament.startsAt == nil ? String(localized: .commonDateTbd) : tournament.statusLabel)] }
        let short = Text(when.firstCapitalized)
        if toDo != nil { return [short] }
        return joined ? [Text("\(word) · \(when)"), Text("\(tick) \(short)")] : [Text(.tournamentsStarts(when: when)), short]
    }
}

// MARK: - The mood of its stadium

struct ArenaMood: Hashable {
    /// It is being played: a stadium in 3D is under its floodlights. By day the rest of the time, as on the website.
    var night: Bool
    /// The lights are down: I am out, or it is finished.
    var dark: Bool

    private static let key = "cards.moods"

    /// As last seen on this phone: a card that comes on screen starts from there, and moves to how it is now.
    static func seen(_ id: UUID) -> ArenaMood? {
        (UserDefaults.standard.dictionary(forKey: key)?[id.uuidString] as? Int).map { ArenaMood(night: $0 & 1 > 0, dark: $0 & 2 > 0) }
    }

    func remember(_ id: UUID) {
        var all = UserDefaults.standard.dictionary(forKey: Self.key) ?? [:]
        let value = (night ? 1 : 0) + (dark ? 2 : 0)
        if all[id.uuidString] as? Int == value { return }
        all[id.uuidString] = value
        UserDefaults.standard.set(all, forKey: Self.key)
    }
}

extension TournamentList {
    func mood(of tournament: Tournament) -> ArenaMood {
        let me = mine[tournament.id]
        return ArenaMood(night: isLive(tournament), dark: me.map { !$0.alive } ?? (tournament.status == .finished))
    }
}

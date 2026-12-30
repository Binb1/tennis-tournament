#if DEBUG
import SwiftUI

/// EXPERIMENT: the tournament card in glass, with its whole stadium on it, seen from above. Launch with `-cards x2`; without
/// it, the card of today. `-court c1` or `c2` sets the size of the court in its bowl, `-bg g1` to `g5` the background of the
/// app (`g0` is today's). `-cardStates 1` to `4` shows a page of samples instead of the real list, `5` samples that change
/// after a few seconds, `7` the longest names. `-cardYear 1` shows the whole year with the card of today too, to compare.
enum CardVariant: String {
    case x2

    static let current = UserDefaults.standard.string(forKey: "cards").flatMap(CardVariant.init)
    static let samplesPage = UserDefaults.standard.integer(forKey: "cardStates")
    static let wholeYear = current != nil || UserDefaults.standard.bool(forKey: "cardYear")
}

/// What a card has to say, worked out once.
struct CardFacts {
    enum Moment { case ahead, join, toPick(Round), picked(Round), inPlay, through, out, won, live, finished }

    let tournament: Tournament
    let moment: Moment
    /// My latest pick.
    let last: LastPick?
    let now: Date
    let isLive: Bool

    init(_ tournament: Tournament, list: TournamentList, now: Date, toPick: Round? = nil) {
        let me = list.mine[tournament.id], last = me.flatMap { list.lastPicks[$0.entryID] }
        self.tournament = tournament
        self.now = now
        self.last = last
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

    var isSlam: Bool { tournament.category == .grandSlam }
    /// Nothing more to expect from it: the lights go down.
    var isOver: Bool { switch moment { case .out, .finished: true; default: false } }
    var mood: ArenaMood {
        if case .won = moment { return ArenaMood(full: true, dark: false) }
        return ArenaMood(full: isLive, dark: isOver)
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

/// A tournament's name, on one or two lines, smaller rather than cut.
struct CardName: View {
    let name: String
    let size: CGFloat
    @Environment(\.dynamicTypeSize) private var typeSize

    init(_ name: String, _ size: CGFloat) { (self.name, self.size) = (name, size) }

    var body: some View {
        Text(name)
            .font(.display(size, relativeTo: .title))
            .textCase(.uppercase)
            .lineSpacing(-size / 7)
            .lineLimit(typeSize.isAccessibilitySize ? 4 : 2)
            .minimumScaleFactor(0.7)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A word on a card: yellow for what I must do, else a darker shade of the card, for 4.5:1 on every court.
struct CardChip: ViewModifier {
    var asked = false
    @Environment(\.dynamicTypeSize) private var typeSize

    func body(content: Content) -> some View {
        // On several lines, the ends of a capsule would cut the words.
        let shape = RoundedRectangle(cornerRadius: typeSize.isAccessibilitySize ? 18 : 40, style: .continuous)
        content
            .font(.subheadline.weight(.semibold))
            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
            .foregroundStyle(asked ? .ballInk : .white)
            .padding(.horizontal, 12).padding(.vertical, 7)
            .background { shape.fill(asked ? AnyShapeStyle(.ball) : AnyShapeStyle(.black.opacity(0.3))) }
            .overlay { shape.strokeBorder(.white.opacity(0.18), lineWidth: 0.75) }
    }
}
#endif

#if DEBUG
import SwiftUI

/// EXPERIMENT: five designs of the tournament card, to compare. Launch with `-cards t1` to `-cards t5`; without it, the
/// card of today. `-cardStates 1` to `4` shows a page of samples instead of the real list.
enum CardVariant: String {
    case t1, t2, t3, t4, t5

    static let current = UserDefaults.standard.string(forKey: "cards").flatMap(CardVariant.init)
    static let samplesPage = UserDefaults.standard.integer(forKey: "cardStates")
}

/// What a card has to say, worked out once for the five designs.
struct CardFacts {
    enum Moment { case ahead, join, toPick(Round), picked(Round), inPlay, through, out, won, live, finished }

    let tournament: Tournament
    let moment: Moment
    /// My latest pick.
    let last: LastPick?
    let now: Date
    /// The next thing to do: the first card of the list.
    var prominent = false

    init(_ tournament: Tournament, list: TournamentList, now: Date, toPick: Round?, prominent: Bool) {
        let me = list.mine[tournament.id], last = me.flatMap { list.lastPicks[$0.entryID] }
        self.tournament = tournament
        self.now = now
        self.prominent = prominent
        self.last = last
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
    var isLive: Bool { tournament.status == .live }
    /// Something is asked of me: the only yellow of a card.
    var isToDo: Bool { switch moment { case .toPick, .join: true; default: false } }

    /// Nothing more to expect from it: the lights are off.
    var isOver: Bool { switch moment { case .out, .finished: true; default: false } }
    var isWon: Bool { if case .won = moment { true } else { false } }
    /// The same number each time for a tournament, to vary its picture.
    var luck: Int { tournament.name.utf8.reduce(0) { ($0 * 31 + Int($1)) % 9973 } }

    var name: String { tournament.shortName }
    var category: String { tournament.test ? String(localized: .tournamentsTest) : tournament.category.label }
    /// "🇫🇷  Grand Slam".
    var place: String { [tournament.flag, category].compactMap { $0 }.joined(separator: "  ") }
    /// "🇫🇷  23 May · Grand Slam".
    var datedPlace: String { [tournament.flag, "\(day) \(month) · \(category)"].compactMap { $0 }.joined(separator: "  ") }
    var day: String { tournament.startsAt?.formatted(.dateTime.day()) ?? "–" }
    var month: String { tournament.startsAt?.formatted(.dateTime.month(.abbreviated)) ?? "" }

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

    /// The round of `status`, as stored.
    var storedRound: String? { if case .toPick(let round) = moment { round.name } else { last?.roundName } }
    var round: String? { storedRound.map(roundName) }

    func left(_ round: Round) -> String { formatLeft(round.locksAt.timeIntervalSince(now)) }

    /// "17h" and "26min": the first one is written big.
    func leftInTwo(_ round: Round) -> (big: String, small: String) {
        let words = left(round).split(separator: "\u{a0}").map(String.init)
        guard words.first?.first?.isNumber == true else { return ("0", "min") }
        // "17h 26min" in English, "17 h 26 min" in French.
        let second = words.dropFirst().firstIndex { $0.first?.isNumber == true } ?? words.count
        return (words[..<second].joined(separator: "\u{a0}"), words[second...].joined(separator: "\u{a0}"))
    }
}

/// The card of the variant asked for.
struct VariantCard: View {
    let variant: CardVariant
    let facts: CardFacts
    @Environment(\.theme) private var playerTheme

    var body: some View {
        Group {
            switch variant {
            case .t1: BowlCard(facts: facts)
            case .t2: TicketCard(facts: facts)
            case .t3: BoardCard(facts: facts)
            case .t4: StandsCard(facts: facts)
            case .t5: WalletCard(facts: facts)
            }
        }
        .foregroundStyle(.white)
        .multilineTextAlignment(.leading)
        .environment(\.theme, facts.tournament.court ?? playerTheme)
        .contentShape(.card)
        .accessibilityElement(children: .combine)
    }
}

extension View {
    /// The picture of a tournament that is over for me: at night, with the lights off.
    func lightsOff(_ off: Bool) -> some View { overlay { if off { Color.black.opacity(0.42) } } }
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
            .minimumScaleFactor(0.75)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Pictures drawn once for a tournament, by day and by night: a list that scrolls only moves them.
enum CardArt {
    private static var images: [String: UIImage] = [:]

    static func image(_ key: String, _ theme: Theme, _ scheme: ColorScheme, size: CGSize, draw: @escaping (GraphicsContext, CGSize) -> Void) -> Image {
        let key = "\(key) \(theme.id) \(scheme) \(size)"
        if let image = images[key] { return Image(uiImage: image) }
        let renderer = ImageRenderer(content: Canvas { context, size in draw(context, size) }.frame(width: size.width, height: size.height))
        renderer.scale = UIScreen.main.scale
        let image = renderer.uiImage ?? UIImage()
        images[key] = image
        return Image(uiImage: image)
    }
}
#endif

#if DEBUG
import SwiftUI

/// t5. A wallet: the next thing to do is a large card whose countdown fills it; the others are cards in a stack, each showing
/// its stadium, its name and one figure.
struct WalletCard: View {
    /// How much of a stacked card the next one hides.
    static let hidden: CGFloat = 50

    struct Stacked: ViewModifier {
        @Environment(\.dynamicTypeSize) private var typeSize

        func body(content: Content) -> some View {
            content.environment(\.cardCovered, true).padding(.bottom, typeSize.isAccessibilitySize ? 0 : -WalletCard.hidden - Space.item)
        }
    }

    let facts: CardFacts
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cardCovered) private var covered

    var body: some View {
        if facts.prominent, case .toPick(let round) = facts.moment { next(round) } else { slim }
    }

    private func next(_ round: Round) -> some View {
        let left = facts.leftInTwo(round)
        return VStack(alignment: .leading, spacing: 0) {
            CardName(facts.name, facts.isSlam ? 40 : 30)
            Text([facts.tournament.flag, "\(facts.category) · \(roundName(round.name))"].compactMap { $0 }.joined(separator: "  "))
                .font(.subheadline.weight(.medium)).padding(.top, 3)
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(left.big).font(.display(96, relativeTo: .largeTitle))
                Text(left.small).font(.display(38, relativeTo: .title))
            }
            .rolling(left.big + left.small, down: true)
            .lineLimit(1).minimumScaleFactor(0.5)
            .frame(maxWidth: 236, alignment: .leading)
            .padding(.vertical, 6)
            Text(.pickPlayer)
                .font(.headline).foregroundStyle(.ballInk)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(.ball, in: .capsule)
        }
        .padding(Space.card)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background { CourtPrint(crop: .card(4)) }
        .clipShape(.card)
        .glassEdge()
    }

    private var slim: some View {
        HStack(spacing: Space.item) {
            if !typeSize.isAccessibilitySize {
                BowlArt(tiers: facts.isSlam ? 3 : 1, crowd: false, degrees: 78, points: facts.isSlam ? 0.098 : 0.085).frame(width: 56)
            }
            VStack(alignment: .leading, spacing: 1) {
                name(facts.isSlam ? 32 : 24)
                HStack(spacing: 6) {
                    if case .inPlay = facts.moment { LiveDot() }
                    Text(line).lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                }
                .font(.subheadline.weight(.medium))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(figure).font(.display(24, relativeTo: .title)).textCase(.uppercase).lineLimit(1).fixedSize()
                .foregroundStyle(facts.isToDo ? StadiumLook.ink : .white)
                .padding(.horizontal, facts.isToDo ? 12 : 0).padding(.vertical, facts.isToDo ? 3 : 0)
                .background { if facts.isToDo { Capsule().fill(.ball) } }
        }
        .frame(minHeight: 46)
        .padding(.leading, 12).padding(.trailing, Space.card).padding(.vertical, 11)
        .padding(.bottom, covered && !typeSize.isAccessibilitySize ? Self.hidden : 0)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background { theme.court(scheme).lightsOff(facts.isOver) }
        .clipShape(.card)
        .glassEdge()
        .shadow(color: .black.opacity(0.45), radius: 9, y: -3)
    }

    /// On one line when it can be, a little smaller if needed: the cards of a stack are the same height.
    private func name(_ size: CGFloat) -> some View {
        ViewThatFits(in: .horizontal) {
            ForEach([size, size * 0.92, size * 0.84], id: \.self) { size in
                Text(facts.name).font(.display(size, relativeTo: .title)).textCase(.uppercase).lineLimit(1)
            }
            CardName(facts.name, size * 0.84)
        }
    }

    private var line: String {
        if case .toPick(let round) = facts.moment { return "\(facts.status ?? "") · \(roundName(round.name))" }
        return facts.status == nil ? facts.place : [facts.player, facts.status].compactMap { $0 }.joined(separator: " · ")
    }
    private var figure: String {
        switch facts.moment {
        case .toPick(let round): facts.leftInTwo(round).big
        case .ahead, .join, .finished: "\(facts.day) \(facts.month)"
        default: facts.storedRound.map(roundShort) ?? facts.status ?? ""
        }
    }
}

extension EnvironmentValues {
    /// The next card of the stack is over the end of this one.
    @Entry var cardCovered = false
}
#endif

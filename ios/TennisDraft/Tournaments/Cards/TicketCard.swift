#if DEBUG
import SwiftUI

/// t2. A ticket: on the stub, the one figure that matters now (the day, the time left, the round), across the tear line the
/// tournament and my player. A Grand Slam's has its stadium printed on it. The stub is yellow when a pick is asked; torn off once I am out or it is over.
struct TicketCard: View {
    let facts: CardFacts
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize

    private var torn: Bool { switch facts.moment { case .out, .finished: true; default: false } }
    private var stub: CGFloat { typeSize.isAccessibilitySize ? 128 : 100 }
    private var slam: Bool { facts.isSlam && !typeSize.isAccessibilitySize }
    private var height: CGFloat { slam ? 196 : facts.status == nil ? 104 : 124 }

    var body: some View {
        HStack(spacing: torn ? 5 : 0) {
            figure
                .frame(width: stub)
                .frame(maxHeight: .infinity)
                .background { (facts.isToDo ? .ball : theme.wall(scheme)).lightsOff(facts.isOver) }
                .clipShape(TicketPart(tearsLeft: false))
                .glassEdge(TicketPart(tearsLeft: false))
                .rotationEffect(.degrees(torn ? -2.5 : 0), anchor: .bottomTrailing)
            VStack(alignment: .leading, spacing: 3) {
                if slam { Spacer(minLength: 82) }
                CardName(facts.name, facts.isSlam ? 34 : 27)
                Text(facts.status == nil ? facts.place : facts.datedPlace).font(.subheadline.weight(.medium))
                if facts.status != nil {
                    Spacer(minLength: 8)
                    line.font(.subheadline.weight(.semibold))
                }
            }
            .padding(.vertical, 14)
            .padding(.leading, 18).padding(.trailing, Space.card)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: facts.status == nil ? .leading : .topLeading)
            .background { TicketPrint(piece: slam ? nil : facts.luck, crowd: facts.isLive || facts.isWon).lightsOff(facts.isOver) }
            .clipShape(TicketPart(tearsLeft: true))
            .glassEdge(TicketPart(tearsLeft: true))
        }
        .frame(minHeight: height)
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: The stub

    @ViewBuilder private var figure: some View {
        switch facts.moment {
        case .toPick(let round):
            let left = facts.leftInTwo(round)
            Figure(big: left.big, small: left.small).rolling(left.big, down: true).foregroundStyle(.ballInk)
        case .join:
            Figure(big: facts.day, small: facts.month).foregroundStyle(.ballInk)
        case .ahead, .live, .finished:
            Figure(big: facts.day, small: facts.month)
        case .won:
            Figure(big: "1", small: facts.status ?? "")
        default:
            Figure(big: facts.storedRound.map(roundShort) ?? "–", small: facts.last == nil ? "" : shortStatus)
        }
    }

    private var shortStatus: String {
        if case .picked(let round) = facts.moment { facts.left(round) } else { facts.status ?? "" }
    }

    private struct Figure: View {
        let big, small: String

        var body: some View {
            VStack(spacing: -4) {
                Text(big).font(.display(54, relativeTo: .title)).lineLimit(1).minimumScaleFactor(0.5)
                Text(small).font(.subheadline.weight(.bold)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .textCase(.uppercase)
            .padding(.horizontal, 8)
        }
    }

    // MARK: My line

    @ViewBuilder private var line: some View {
        switch facts.moment {
        case .toPick(let round):
            Text("\(String(localized: .pickPlayer)) · \(roundName(round.name))")
        case .inPlay:
            HStack(spacing: 7) { LiveDot(); Text(facts.player ?? "") }
        default:
            Text(facts.player ?? facts.status ?? "")
        }
    }
}

/// Half a ticket: a round notch at each end of its tear line.
private nonisolated struct TicketPart: Shape {
    let tearsLeft: Bool

    func path(in rect: CGRect) -> Path {
        let radii = tearsLeft
            ? RectangleCornerRadii(bottomTrailing: 22, topTrailing: 22)
            : RectangleCornerRadii(topLeading: 22, bottomLeading: 22)
        let x = tearsLeft ? rect.minX : rect.maxX, r = 8.0
        var holes = Path()
        for y in [rect.minY, rect.maxY] { holes.addEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)) }
        // The perforation.
        for y in stride(from: rect.minY + 15, to: rect.maxY - 13, by: 9) { holes.addEllipse(in: CGRect(x: x - 1.75, y: y - 1.75, width: 3.5, height: 3.5)) }
        return Path(roundedRect: rect, cornerRadii: radii, style: .continuous).subtracting(holes)
    }
}

/// The court printed on the ticket, tone on tone, or the whole stadium.
private struct TicketPrint: View {
    let piece: Int?
    let crowd: Bool
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme

    var body: some View {
        if let piece {
            CourtPrint(crop: .card(piece)).overlay { theme.court(scheme).opacity(0.8) }
        } else {
            theme.court(scheme).overlay(alignment: .topTrailing) {
                BowlArt(tiers: 3, crowd: crowd, degrees: 78, points: 0.42).frame(width: 0, height: 0).offset(x: -112, y: 2)
            }
        }
    }
}
#endif

#if DEBUG
import SwiftUI

/// t3. The corner of a court, drawn by its own lines: the name on the court, the date beyond the sideline, and on the wall
/// behind the baseline the scoreboard, with a box for each round.
struct BoardCard: View {
    let facts: CardFacts
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 3) {
                    CardName(facts.name, facts.isSlam ? 40 : 28)
                    Text(facts.place).font(.subheadline.weight(.medium))
                }
                .padding(.horizontal, Space.card).padding(.vertical, facts.isSlam ? 20 : 14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .background { theme.court(scheme).lightsOff(facts.isOver) }
                Rectangle().fill(.white.opacity(scheme == .dark ? 0.85 : 1)).frame(width: 4)
                VStack(spacing: -3) {
                    Text(facts.day).font(.display(facts.isSlam ? 46 : 36, relativeTo: .title))
                    Text(facts.month).font(.footnote.weight(.bold)).textCase(.uppercase)
                }
                .lineLimit(1).fixedSize()
                .frame(minWidth: 76, maxHeight: .infinity)
                .background { theme.surround(scheme).lightsOff(facts.isOver) }
            }
            .fixedSize(horizontal: false, vertical: true)
            if facts.status != nil {
                board
            }
        }
        .clipShape(.card)
        .glassEdge()
    }

    private var board: some View {
        VStack(alignment: .leading, spacing: 11) {
            AdaptiveStack(spacing: Space.item) {
                HStack(spacing: 7) {
                    if case .inPlay = facts.moment { LiveDot() }
                    Text(facts.player ?? facts.status ?? "")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if case .toPick(let round) = facts.moment {
                    Text(facts.left(round)).rolling(facts.left(round), down: true)
                } else if facts.player != nil {
                    Text(facts.status ?? "")
                }
            }
            .font(.headline)
            if hasRun {
                HStack(spacing: 5) {
                    ForEach(1...rounds, id: \.self) { box($0) }
                }
            }
        }
        .padding(.horizontal, Space.card).padding(.top, 13).padding(.bottom, Space.card)
        .background { theme.wall(scheme).lightsOff(facts.isOver) }
        .overlay(alignment: .top) { Rectangle().fill(.white.opacity(scheme == .dark ? 0.85 : 1)).frame(height: 4) }
    }

    // MARK: The rounds

    private enum Fill { case won, asked, mine, lost, none }

    /// Not in a tournament I did not play.
    private var hasRun: Bool { switch facts.moment { case .live, .finished: false; default: true } }
    private var rounds: Int { max(1, Int(log2(Double(max(2, facts.tournament.drawSize))).rounded(.up))) }

    private func fill(_ idx: Int) -> Fill {
        switch facts.moment {
        case .toPick(let round): idx < round.idx ? .won : idx == round.idx ? .asked : .none
        case .picked, .inPlay: facts.last.map { idx < $0.roundIdx ? .won : idx == $0.roundIdx ? .mine : .none } ?? .none
        case .through: idx <= facts.last?.roundIdx ?? 0 ? .won : .none
        case .out: facts.last.map { idx < $0.roundIdx ? .won : idx == $0.roundIdx ? .lost : .none } ?? .none
        case .won: .won
        case .join: idx == 1 ? .asked : .none
        default: .none
        }
    }

    private func box(_ idx: Int) -> some View {
        let fill = fill(idx), shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        return Text(short(idx))
            .font(.display(20, relativeTo: .headline))
            .lineLimit(1).minimumScaleFactor(0.6)
            .foregroundStyle(fill == .won || fill == .asked ? StadiumLook.ink : .white)
            .frame(maxWidth: .infinity, minHeight: 38)
            .background {
                switch fill {
                case .won: shape.fill(.white)
                case .asked: shape.fill(.ball)
                case .mine: shape.fill(.white.opacity(0.2))
                case .lost, .none: shape.fill(.black.opacity(0.28))
                }
            }
            .overlay { if fill == .mine { shape.strokeBorder(.white, lineWidth: 2) } }
            .overlay {
                if fill == .lost { // crossed out
                    GeometryReader { box in
                        Path { $0.addLines([CGPoint(x: 0, y: box.size.height), CGPoint(x: box.size.width, y: 0)]) }.stroke(.white, lineWidth: 3)
                    }
                    .clipShape(shape)
                    shape.strokeBorder(.white, lineWidth: 2)
                }
            }
    }

    private func short(_ idx: Int) -> String {
        switch rounds - idx {
        case 0: String(localized: .roundShortFinal)
        case 1: String(localized: .roundShortSf)
        case 2: String(localized: .roundShortQf)
        case 3 where idx > 1: String(localized: .roundShortR16)
        default: String(localized: .roundShortNth(n: String(idx)))
        }
    }
}
#endif

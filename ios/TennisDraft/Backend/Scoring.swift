import SwiftUI

/// Season points (src/lib/scoring.ts, mirror of migration 0014): a round won is worth its weight, counted back
/// from the final, times the tournament's multiplier. The pool winner and a right champion prediction: +10 × multiplier each.
nonisolated enum Category: String, Codable, CaseIterable, Sendable {
    case atp250, atp500, masters1000
    case grandSlam = "grand_slam"

    /// An unknown category counts as an ATP 250, as on the website.
    init(from decoder: Decoder) throws {
        self = Category(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .atp250
    }

    var multiplier: Int {
        switch self {
        case .atp250: 2
        case .atp500: 3
        case .masters1000: 5
        case .grandSlam: 8
        }
    }

    /// The category's code colour: light tones, dark text, readable on any background. Warmer up the ladder.
    var color: Color {
        switch self {
        case .atp250: Color(hex: 0xa3e4c5)
        case .atp500: Color(hex: 0x9fd0f5)
        case .masters1000: Color(hex: 0xd2b8ff)
        case .grandSlam: Color(hex: 0xf6c945)
        }
    }

    var label: String {
        switch self {
        case .atp250: String(localized: .categoryAtp250)
        case .atp500: String(localized: .categoryAtp500)
        case .masters1000: String(localized: .categoryMasters1000)
        case .grandSlam: String(localized: .categoryGrandSlam)
        }
    }

    static let bonus = 10
    var bonusPoints: Int { Self.bonus * multiplier }

    /// Weight of a round by the rounds still to play after it: final, semis, quarters, 8es, 16es, then 1.
    static func weight(left: Int) -> Int {
        let weights = [10, 7, 5, 3, 2]
        return left < weights.count ? weights[left] : 1
    }

    func roundPoints(idx: Int, lastIdx: Int) -> Int { Self.weight(left: lastIdx - idx) * multiplier }

    /// A perfect run: every round won, pool won, champion predicted.
    func maxPoints(rounds: Int) -> Int {
        (0..<rounds).map { Self.weight(left: $0) }.reduce(0, +) * multiplier + 2 * bonusPoints
    }
}

/// Rounds of a draw before its rounds exist.
nonisolated func roundsOfDraw(_ drawSize: Int) -> Int { max(1, Int(log2(Double(drawSize)).rounded())) }

import Foundation
import Testing
@testable import TennisDraft

/// The season order and ties (src/lib/season.ts rankSeason).
struct SeasonTests {
    private func row(_ name: String, points: Int, played: Int = 1, won: Int = 0, rounds: Int = 0) -> SeasonRow {
        SeasonRow(season: 2026, userID: UUID(), username: name, deletedAt: nil, points: points, roundsWon: rounds, tournamentsWon: won, tournamentsPlayed: played)
    }

    @Test func pointsFirstThenTournamentsPlayedWonAndRoundsWon() {
        let ranked = rankSeason([
            row("a", points: 10, played: 1), row("b", points: 20), row("c", points: 10, played: 2),
            row("d", points: 10, played: 2, won: 1), row("e", points: 10, played: 2, won: 1, rounds: 3),
        ])
        #expect(ranked.map(\.row.username) == ["b", "e", "d", "c", "a"])
        #expect(ranked.map(\.rank) == [1, 2, 3, 4, 5])
    }

    @Test func equalRowsShareARankAndTheNextOneSkips() {
        let ranked = rankSeason([row("c", points: 5), row("a", points: 9), row("b", points: 9), row("d", points: 1)])
        #expect(ranked.map(\.row.username) == ["a", "b", "c", "d"])
        #expect(ranked.map(\.rank) == [1, 1, 3, 4])
        #expect(ranked.map(\.tied) == [true, true, false, false])
    }

    /// The same rule as the website (src/components/season/season.ts currentSeason).
    @Test func aPastYearNeverComesBack() {
        #expect(Tour.current([(2026, true), (2026, false), (2027, false)], today: 2027) == 2027) // one of 2026 was left open
        #expect(Tour.current([(2026, true), (2027, false)], today: 2026) == 2027) // this one is over
        #expect(Tour.current([(2026, true), (2026, false), (2027, false)], today: 2026) == 2026)
        #expect(Tour.current([(2026, true)], today: 2027) == 2026)
        #expect(Tour.current([], today: 2027) == 2027)
    }
}

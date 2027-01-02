import Foundation
import Testing
@testable import TennisDraft

/// "Starts in 4 days": counted in calendar days of the player's time zone (Backend/Tournament.swift).
@MainActor struct WhenTests {
    private func when(_ date: String, now: String = "2026-12-31T22:30:00Z", zone: String = "Europe/Paris", language: String = "en") throws -> String? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: zone))
        return try whenWords(Date(date, strategy: .iso8601), now: Date(now, strategy: .iso8601), calendar: calendar, locale: Locale(identifier: language))
    }

    @Test func countsCalendarDays() throws {
        #expect(try when("2026-12-31T10:00:00Z") == "today") // already begun, but still today
        #expect(try when("2026-12-31T23:30:00Z") == "tomorrow") // an hour later, after midnight in Paris
        #expect(try when("2026-12-31T23:30:00Z", zone: "America/New_York") == "today")
        #expect(try when("2027-01-04T00:00:00Z") == "in 4 days")
        #expect(try when("2027-01-04T00:00:00Z", zone: "America/New_York") == "in 3 days") // the 3rd there, as its card says
        #expect(try when("2027-01-20T00:00:00Z") == "in 20 days")
        #expect(try when("2027-01-23T00:00:00Z") == "in 3 weeks")
        #expect(try when("2027-05-23T00:00:00Z") == "in 5 months")
        #expect(try when("2026-12-30T10:00:00Z") == nil)
        #expect(try when("2027-01-04T00:00:00Z", language: "fr") == "dans 4 jours")
        #expect(try when("2027-01-01T00:00:00Z", language: "es") == "mañana")
    }

    /// The Live tab: from 4 days before the start until it is live, mine first, then by start.
    @Test func showsWhatStartsSoon() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Paris"))
        func tournament(_ name: String, _ start: String, _ status: TournamentStatus = .registration, test: Bool = false) throws -> Tournament {
            Tournament(id: UUID(), name: name, tour: "ATP", drawSize: 32, status: status, startsAt: try Date(start + "T00:00:00Z", strategy: .iso8601), theme: nil,
                       lateJoin: true, test: test, category: .atp250, country: nil, players: [])
        }
        let mine = try tournament("mine", "2027-01-06")
        let list = TournamentList(
            tournaments: try [
                tournament("too far", "2027-01-07"), tournament("fourth day", "2027-01-06"), mine, tournament("begun", "2027-01-01"),
                tournament("forgotten", "2026-11-01"), tournament("live", "2027-01-01", .live), tournament("test", "2027-01-03", test: true),
            ],
            mine: [mine.id: EntryStatus(entryID: UUID(), tournamentID: mine.id, alive: true, eliminatedRound: nil)], openRound: [:], lastPicks: [:]
        )
        let soon = try list.startingSoon(now: Date("2027-01-02T22:30:00Z", strategy: .iso8601), calendar: calendar)
        #expect(soon.map(\.name) == ["mine", "begun", "fourth day"])
    }
}

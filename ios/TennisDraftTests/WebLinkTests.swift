import Foundation
import Testing
@testable import TennisDraft

/// The links of the website that the app opens (Backend/WebLink.swift).
struct WebLinkTests {
    @Test func invitationsAndTournamentsOpenInTheApp() throws {
        let id = UUID()
        #expect(WebLink(try #require(URL(string: "https://tennisdraft.com/rejoindre/abc234"))) == .invite(code: "ABC234"))
        #expect(WebLink(try #require(URL(string: "https://tennisdraft.com/tournois/\(id.uuidString.lowercased())"))) == .tournament(id))
    }

    @Test func otherAddressesDoNot() throws {
        for address in ["https://tennisdraft.com", "https://tennisdraft.com/tournois/x", "https://example.com/tournois", "https://tennisdraft.com/ligues/x", "https://example.com/rejoindre/ABC234"] {
            #expect(WebLink(try #require(URL(string: address))) == nil)
        }
    }

    /// A tapped notification opens its tournament through such a link, or their list.
    @Test func tournamentLink() {
        let id = UUID()
        #expect(WebLink(WebLink.url(tournament: id)) == .tournament(id))
        #expect(WebLink(WebLink.tournaments) == .tournamentList)
    }
}

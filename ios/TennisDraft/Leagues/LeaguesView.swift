import SwiftUI

/// The Leagues tab (src/pages/Leagues.tsx): the leagues I joined, then join one with a code or create one.
struct LeaguesView: View {
    let store: SeasonStore
    /// The sheet open, held by the tabs: an invitation link opens it from anywhere.
    @Binding var form: LeagueForm?
    /// The league just created or joined, opened as the website does.
    @State private var opened: League?

    var body: some View {
        CourtList {
            OfflineNote(since: store.leaguesOffline)
            if let error = store.leaguesError { ErrorRow(message: error) { await store.loadLeagues(refresh: true) } }
            if let leagues = store.leagues {
                Section { Text(.leaguesIntro(max: String(League.maximum))).courtNote() }
                if leagues.isEmpty {
                    Section { Text(.leaguesNone) }
                } else {
                    Section {
                        ForEach(leagues) { league in
                            NavigationLink(value: league) { RowLabel(title: league.name, subtitle: subtitle(league)).chevron() }
                        }
                    }
                }
                if leagues.count >= League.maximum {
                    Section { Text(.leaguesFull(max: String(League.maximum))) }
                } else {
                    Section {
                        Button(.leaguesJoinTitle) { form = .join() }
                        Button(.leaguesCreateTitle) { form = .create }
                    }
                    .fontWeight(.semibold)
                }
            } else if store.leaguesError == nil {
                LoadingView()
            }
        }
        .navigationTitle(.leaguesTitle)
        .navigationDestination(for: League.self) { LeagueView(store: store, id: $0.id).trackScreen("league") }
        .navigationDestination(item: $opened) { LeagueView(store: store, id: $0.id).trackScreen("league") }
        .sheet(item: $form) { form in
            LeagueFormView(form: form, store: store) { id in opened = id.flatMap(store.league) }
        }
        .refreshable { await store.loadLeagues(refresh: true) }
        .task { await store.loadLeagues() }
        .task { await store.loadSeason() }
    }

    private func subtitle(_ league: League) -> String {
        let members = String(localized: .leaguesMembers(count: league.members.count))
        return league.ownerID == store.userID ? "\(members) · \(String(localized: .leaguesOwner))" : members
    }
}

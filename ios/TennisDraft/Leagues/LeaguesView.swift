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
                if leagues.isEmpty {
                    Section { Text(.leaguesNone) }
                } else {
                    Section {
                        ForEach(leagues) { league in
                            NavigationLink(value: league) { LeagueCard(league: league, subtitle: league.subtitle(for: store.userID), place: place(in: league)) }
                                .buttonStyle(.pressable)
                                .onCourtRow()
                        }
                    }
                }
                if leagues.count >= League.maximum {
                    Section { Text(.leaguesFull(max: String(League.maximum))) }
                } else {
                    Section {
                        GlassEffectContainer {
                            VStack(spacing: Space.item) {
                                Button(.leaguesCreateTitle) { form = .create }.buttonStyle(.primary)
                                Button(.leaguesJoinTitle) { form = .join() }.buttonStyle(.secondary)
                            }
                        }
                        .onCourtRow()
                    }
                }
                Section { Text(.leaguesIntro(max: String(League.maximum))).courtNote() }
            } else if store.leaguesError == nil {
                LoadingView()
            }
        }
        .animation(.arrive, value: store.leagues)
        .pageTitle(.leaguesTitle, large: true)
        .navigationDestination(for: League.self) { LeagueView(store: store, id: $0.id).trackScreen("league") }
        .navigationDestination(item: $opened) { LeagueView(store: store, id: $0.id).trackScreen("league") }
        .sheet(item: $form) { form in
            LeagueFormView(form: form, store: store) { id in opened = id.flatMap(store.league) }
        }
        .refreshable { await store.loadLeagues(refresh: true) }
        .task { await store.loadLeagues() }
        .task { await store.loadSeason() }
    }

    /// "2nd · 163 pts", once the season has started.
    private func place(in league: League) -> String? {
        guard let data = store.season, !data.isPreSeason(data.current),
              let me = data.ranking(of: data.current, among: league.memberIDs).first(where: { $0.id == store.userID }) else { return nil }
        return "\(rankOrdinal(me.rank)) · \(me.row.points) \(String(localized: .seasonPts))"
    }
}

extension League {
    /// "4 members · Creator".
    func subtitle(for userID: UUID) -> String {
        let members = String(localized: .leaguesMembers(count: members.count))
        return ownerID == userID ? "\(members) · \(String(localized: .leaguesOwner))" : members
    }
}

/// A league as a card of the court, like a tournament.
private struct LeagueCard: View {
    let league: League
    let subtitle: String
    let place: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(league.name)
                .font(.display(28, relativeTo: .title))
                .textCase(.uppercase)
                .lineSpacing(-4)
                .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : 232, alignment: .leading) // beside the lines
                .fixedSize(horizontal: false, vertical: true)
            Text(subtitle).font(.subheadline.weight(.medium))
            if let place {
                Spacer(minLength: 20)
                Text(place).chip()
            }
        }
        .foregroundStyle(.white)
        .multilineTextAlignment(.leading)
        .padding(Space.card)
        .frame(maxWidth: .infinity, minHeight: place == nil ? 110 : 150, alignment: .topLeading)
        .background { CourtPrint(crop: .card(0)) }
        .clipShape(.card)
        .glassEdge()
        .contentShape(.card)
        .accessibilityElement(children: .combine)
    }
}

import SwiftUI

/// The Leagues tab (src/pages/Leagues.tsx): the leagues I joined, then join one with a code or create one.
struct LeaguesView: View {
    let store: SeasonStore
    /// The sheet open, held by the tabs: an invitation link opens it from anywhere.
    @Binding var form: LeagueForm?
    /// The league just created or joined, opened as the website does.
    @State private var opened: League?
    @Namespace private var zoom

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
                        // Side by side under my leagues, where they fit.
                        ButtonPair(beside: !leagues.isEmpty) {
                            Button(.leaguesCreateTitle) { form = .create }.buttonStyle(leagues.isEmpty ? .primary : .secondary).growsInto(LeagueForm.create.id, zoom)
                            Button(.leaguesJoinTitle) { form = .join() }.buttonStyle(.secondary).growsInto(LeagueForm.join().id, zoom)
                        }
                        .onCourtRow()
                    }
                }
                if leagues.isEmpty { Section { Text(.leaguesIntro(max: String(League.maximum))).courtNote() } }
            } else if store.leaguesError == nil {
                LoadingView()
            }
        }
        .animation(.arrive, value: store.leagues)
        .sensoryFeedback(.success, trigger: opened) { $1 != nil }
        .pageTitle(.leaguesTitle, large: true)
        .navigationDestination(for: League.self) { LeagueView(store: store, id: $0.id).trackScreen("league") }
        .navigationDestination(item: $opened) { LeagueView(store: store, id: $0.id).trackScreen("league") }
        .sheet(item: $form) { form in
            LeagueFormView(form: form, store: store) { id in opened = id.flatMap(store.league) }.grows(from: form.id, zoom)
        }
        .refreshable { await store.loadLeagues(refresh: true) }
        .task { await store.loadLeagues() }
        .task { await store.loadSeason() }
    }

    /// Mine, once the season has started.
    private func place(in league: League) -> Ranked? {
        guard let data = store.season, !data.isPreSeason(data.current) else { return nil }
        return data.ranking(of: data.current, among: league.memberIDs).first { $0.id == store.userID }
    }
}

extension League {
    /// "4 members · Creator".
    func subtitle(for userID: UUID) -> String {
        let members = String(localized: .leaguesMembers(count: members.count))
        return ownerID == userID ? "\(members) · \(String(localized: .leaguesOwner))" : members
    }
}

private struct ButtonPair<Content: View>: View {
    let beside: Bool
    @ViewBuilder let content: Content
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = beside && typeSize < .xxLarge ? AnyLayout(HStackLayout(spacing: Space.item)) : AnyLayout(VStackLayout(spacing: Space.item))
        layout { content }
    }
}

/// A league as a card, laid out like a tournament's: my place, its name, and a line about it.
private struct LeagueCard: View {
    let league: League
    let subtitle: String
    let place: Ranked?

    var body: some View {
        AdaptiveStack(spacing: Space.item) {
            if let place { Text(rankOrdinal(place.rank)).font(.display(32, relativeTo: .title)).textCase(.uppercase).frame(minWidth: 46) }
            VStack(alignment: .leading, spacing: 1) {
                Text(league.name).font(.display(27, relativeTo: .title)).textCase(.uppercase).lineSpacing(-4).fixedSize(horizontal: false, vertical: true)
                SecondLine([subtitle, place.map { "\($0.row.points) \(String(localized: .seasonPts))" }].compactMap { $0 }.joined(separator: " · "))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(.white)
        .multilineTextAlignment(.leading)
        .padding(Space.card)
        .frame(minHeight: 84)
        .pane()
        .contentShape(.card)
        .accessibilityElement(children: .combine)
    }
}

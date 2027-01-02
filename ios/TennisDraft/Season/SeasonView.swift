import SwiftUI

/// How the season works: pages opened from the Season tab and from Settings, and from one another.
enum SeasonPage: Hashable { case points, rules, everyRule }

extension View {
    func seasonPages() -> some View {
        navigationDestination(for: SeasonPage.self) { page in
            switch page {
            case .points: PointsView().trackScreen("points")
            case .rules: RulesView().trackScreen("rules")
            case .everyRule: EveryRuleView().trackScreen("every_rule")
            }
        }
    }
}

/// The Season tab (src/pages/Season.tsx), a purpose each: my route on the globe, my results, the ranking of the year.
struct SeasonView: View {
    @Bindable var store: SeasonStore
    /// The stop chosen on the globe; nil: where I am now.
    @State private var picked: UUID?
    /// For the time left, every half minute.
    @State private var now = Date.now
    @Namespace private var zoom

    var body: some View {
        CourtPage(fits: store.tab == .route) {
            Color.clear.frame(height: 6) // its name is in the bar: the room goes to the globe
        } tabs: {
            TextTabs(tabs: [(.route, .tourRoute), (.results, .tourResults), (.ranking, .profileRanking)], selection: $store.tab)
        } content: {
            switch store.tab {
            case .route:
                mySeason { RouteView(stops: $0, list: $1, now: now, zoom: zoom, picked: $picked, choose: choose) }
            case .results:
                mySeason { ResultsView(stops: $0, list: $1, ranked: store.season?.everyone[year] ?? [], userID: store.userID, now: now) { choose($0, from: $1); withAnimation(.move) { store.tab = .route } } }
            case .ranking: RankingView(store: store, season: year)
            }
        }
        .barTitle(title)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { yearMenu } }
        .refreshable { await store.refresh() }
        .onReceive(Timer.publish(every: 30, on: .main, in: .common).autoconnect()) { now = $0 }
        .task { await store.loadTour() }
        .task { await store.loadSeason() }
        .task { await store.loadLeagues() }
        .onChange(of: store.tab) { _, tab in if tab != .route { Analytics.screen(tab == .ranking ? "season_ranking" : "season_results") } }
        .onChange(of: year) { picked = nil }
        .opensTournaments(userID: store.userID, zoom: zoom)
        .seasonPages()
    }

    private var title: String { String(localized: .seasonTitle(year: String(year))) }
    /// One year for the three tabs; the profile can choose it too.
    private var year: Int { store.year ?? store.tour?.current ?? store.season?.current ?? Calendar.utc.component(.year, from: .now) }

    @ViewBuilder private var yearMenu: some View {
        let years = Set((store.tour?.years ?? []) + (store.season?.seasons ?? [])).sorted(by: >)
        if years.count > 1 {
            Menu {
                Picker(selection: Binding { year } set: { store.year = $0 }) { ForEach(years, id: \.self) { Text(verbatim: String($0)).tag($0) } } label: { Text(title) }.pickerStyle(.inline)
            } label: {
                Text(verbatim: String(year)).font(.headline)
            }
        }
    }

    /// nil: where I am now.
    private func choose(_ id: UUID?, from: String) {
        guard id != picked else { return }
        Analytics.track(.seasonStopChosen(via: from))
        withAnimation(.arrive) { picked = id }
    }

    @ViewBuilder private func mySeason(@ViewBuilder _ content: ([Stop], TournamentList) -> some View) -> some View {
        OfflineNote(since: store.tourOffline)
        if let error = store.tourError { ErrorRow(message: error) { await store.loadTour(refresh: true) } }
        if let tour = store.tour {
            let stops = tour.stops(of: year)
            if stops.isEmpty { Section { Text(.tournamentsEmpty) } } else { content(stops, tour.list) }
        } else if store.tourError == nil {
            LoadingView()
        }
    }
}

/// A choice in a chip, with its name only for VoiceOver.
struct ChipMenu<Value: Hashable>: View {
    let label: LocalizedStringResource
    @Binding var selection: Value
    let options: [(value: Value, name: String)]

    init(_ label: LocalizedStringResource, selection: Binding<Value>, options: [(value: Value, name: String)]) {
        self.label = label
        _selection = selection
        self.options = options
    }

    var body: some View {
        Menu {
            Picker(selection: $selection.animation(.move)) { ForEach(options, id: \.value) { Text($0.name).tag($0.value) } } label: { Text(label) }.pickerStyle(.inline)
        } label: {
            HStack(spacing: 7) {
                Text(options.first { $0.value == selection }?.name ?? "")
                Image(systemName: "chevron.down").font(.caption.weight(.semibold)).accessibilityHidden(true)
            }
            .chip()
            .contentShape(.rect.inset(by: -7))
        }
        .buttonStyle(.pressable)
        .accessibilityHint(Text(label))
    }
}

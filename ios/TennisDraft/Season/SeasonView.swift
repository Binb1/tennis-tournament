import SwiftUI

/// How the season works: pages opened from the Season tab and from Settings, and from one another.
enum SeasonPage: Hashable { case points, rules }

extension View {
    func seasonPages() -> some View {
        navigationDestination(for: SeasonPage.self) { page in
            switch page {
            case .points: PointsView().trackScreen("points")
            case .rules: RulesView().trackScreen("rules")
            }
        }
    }
}

/// The Season tab (src/pages/Season.tsx): my season on a globe, then the ranking of the year.
struct SeasonView: View {
    private enum Tab { case mine, ranking }

    let store: SeasonStore
    @State private var tab = Tab.mine
    /// For the time left, every half minute.
    @State private var now = Date.now
    @Namespace private var zoom
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        CourtPage {
            PageHeader(title: title)
        } tabs: {
            HStack(spacing: 0) {
                TextTabs(tabs: [(.mine, .tourMySeason), (.ranking, .profileRanking)], selection: $tab)
                if !typeSize.isAccessibilitySize { yearMenu.layoutPriority(1) }
            }
        } content: {
            if typeSize.isAccessibilitySize { yearMenu.onCourtRow() } // no room beside the tabs
            switch tab {
            case .mine: mySeason
            case .ranking: RankingView(store: store, season: year)
            }
        }
        .barTitle(title)
        .refreshable { await store.refresh() }
        .onReceive(Timer.publish(every: 30, on: .main, in: .common).autoconnect()) { now = $0 }
        .task { await store.loadTour() }
        .task { await store.loadSeason() }
        .task { await store.loadLeagues() }
        .onChange(of: tab) { _, tab in if tab == .ranking { Analytics.screen("season_ranking") } }
        .opensTournaments(userID: store.userID, zoom: zoom)
        .seasonPages()
    }

    private var title: String { String(localized: .seasonTitle(year: String(year))) }
    /// One year for the two tabs; the profile can choose it too.
    private var year: Int { store.year ?? store.tour?.current ?? store.season?.current ?? Calendar.utc.component(.year, from: .now) }

    @ViewBuilder private var yearMenu: some View {
        let years = Set((store.tour?.years ?? []) + (store.season?.seasons ?? [])).sorted(by: >)
        if years.count > 1 { ChipMenu(.seasonTitle(year: String(year)), selection: Binding { year } set: { store.year = $0 }, options: years.map { ($0, String($0)) }) }
    }

    @ViewBuilder private var mySeason: some View {
        OfflineNote(since: store.tourOffline)
        if let error = store.tourError { ErrorRow(message: error) { await store.loadTour(refresh: true) } }
        if let tour = store.tour {
            let stops = tour.stops(of: year)
            if stops.isEmpty {
                Section { Text(.tournamentsEmpty) }
            } else {
                MySeasonView(stops: stops, list: tour.list, ranked: store.season?.everyone[year] ?? [], userID: store.userID, now: now, zoom: zoom).id(year)
            }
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

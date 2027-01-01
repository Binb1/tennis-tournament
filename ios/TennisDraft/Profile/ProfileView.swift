import SwiftUI

/// The Profile tab (src/pages/Profile.tsx): who I am, then a season of mine in numbers and in stadiums. Settings are one tap away.
struct ProfileView: View {
    /// The way to the settings. (A link that holds its view would lose them when a page opens from there.)
    private enum Page { case settings }

    let profile: Profile
    let seasons: SeasonStore
    @State private var store: ProfileStore
    @State private var chosen: Int?
    @Namespace private var zoom
    @Environment(\.openTab) private var openTab

    init(profile: Profile, seasons: SeasonStore) {
        self.profile = profile
        self.seasons = seasons
        _store = State(initialValue: ProfileStore(userID: profile.id))
    }

    var body: some View {
        CourtPage {
            PageHeader(title: profile.username) { SocialLinks(x: store.xHandle, instagram: store.instagramHandle) }
        } content: {
            OfflineNote(since: [store.offlineSince, seasons.seasonOffline, seasons.tourOffline].compactMap { $0 }.min())
            if let error = seasons.tourError ?? store.error { ErrorRow(message: error) { await load() } }
            if let tour = seasons.tour { season(of: tour) } else if seasons.tourError == nil { LoadingView() }
        }
        .animation(.arrive, value: seasons.tour == nil)
        .barTitle(profile.username)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(value: Page.settings) { Label(.settingsTitle, systemImage: "gearshape") }
            }
        }
        .navigationDestination(for: Page.self) { _ in SettingsView(store: store) }
        .opensTournaments(userID: profile.id, zoom: zoom)
        .seasonPages()
        .refreshable { await load() }
        .task { await seasons.loadSeason() }
        .task { await seasons.loadTour() }
        .task { await store.load() }
    }

    private func load() async {
        async let socials: Void = store.load()
        async let tour: Void = seasons.loadTour(refresh: true)
        async let season: Void = seasons.loadSeason(refresh: true)
        _ = await (socials, tour, season)
    }

    @ViewBuilder private func season(of tour: Tour) -> some View {
        let year = chosen ?? tour.current, stops = tour.stops(of: year), ranking = seasons.season?.everyone[year] ?? []
        YearTabs(years: tour.years, year: Binding { year } set: { chosen = $0 })
        if let me = ranking.first(where: { $0.id == profile.id }) {
            Section {
                SeasonNumbers(me: me, players: ranking.count, preSeason: seasons.season?.isPreSeason(year) ?? true)
                let live = stops.filter(\.stillIn).map(\.place)
                if !live.isEmpty { Text(.playerStillIn(places: live.formatted(.list(type: .and)))).font(.subheadline) }
            } header: {
                AsideHeader(title: String(localized: .profileMySeason(year: "\(year)"))) {
                    Button { Analytics.track(.globeOpened); seasons.year = year; openTab(.season) } label: { Text(.playerGlobe).chip().contentShape(.rect.inset(by: -7)) }.buttonStyle(.pressable)
                }
            }
        }
        Stadiums(stops: stops, mine: true, zoom: zoom).id(year)
        if !stops.contains(where: { $0.entry != nil }) {
            Section { Button(.profileSeeTournaments) { openTab(.tournaments) }.buttonStyle(.secondary).onCourtRow() }
        }
        MostPicked(stops: stops)
    }
}

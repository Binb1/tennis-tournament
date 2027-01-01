import SwiftUI

/// The first launch on a phone: the game in three pages, the season on its globe, then the pick reminder. The others have the
/// stadium of a Slam, and each page its court.
struct IntroView: View {
    private enum Page: String { case pick, once, win, season, reminders }

    /// Once the last page has been seen, this never comes back.
    private static let seenKey = "intro-seen"
    static var isDue: Bool { !UserDefaults.standard.bool(forKey: seenKey) }

    let done: () -> Void
    /// The Slams in the order of the calendar, from the next one, which comes back at the end: the first is the stadium of the opening.
    private let slams: [Theme.ID]
    @State private var pages: [Page] = [.pick, .once, .win, .season, .reminders]
    @State private var current: Int? = 0
    @State private var scroll = Scroll()
    @State private var asking = false
    /// Where the route of the season page is.
    @State private var stop = 0
    /// How high the words of each page are.
    @State private var words: [Int: CGFloat] = [:]
    @Environment(Opening.self) private var opening
    @Environment(Reminders.self) private var reminders
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(from slam: Theme.ID, done: @escaping () -> Void) {
        let all = ThemeStore.slams.map(\.id), first = all.firstIndex(of: slam) ?? 0
        slams = all[first...] + all[..<first] + [slam]
        self.done = done
    }

    private var index: Int { current ?? 0 }
    private var isLast: Bool { index == pages.count - 1 }

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { screen in
                ScrollView(.horizontal) {
                    HStack(spacing: 0) {
                        ForEach(pages.indices, id: \.self) { page(pages[$0], at: $0, size: screen.size).frame(width: screen.size.width) }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.paging)
                .scrollPosition(id: $current)
                .scrollIndicators(.hidden)
                .scrollEdgeEffectHidden(true, for: .all) // it would blur the grain under the status bar
                .scrollClipDisabled()
                .onScrollGeometryChange(for: Double.self) { $0.contentOffset.x / max(1, $0.containerSize.width) } action: { scroll.at = $1 }
                .onScrollPhaseChange { scroll.still = $1 == .idle }
            }
            controls.rising(3, opening.leaving)
        }
        .foregroundStyle(.white)
        .background { Floors(slams: slams, scroll: scroll, ready: opening.done) }
        .sensoryFeedback(.selection, trigger: index)
        .trackScreen("onboarding")
        .task {
            await reminders.readPermission()
            if reminders.permission != .notDetermined { pages.removeLast() } // iOS has had its answer
            Analytics.track(.onboardingStarted)
            seen()
        }
        .onChange(of: index) {
            seen()
            Task {
                try? await Task.sleep(for: .seconds(0.6))
                AccessibilityNotification.ScreenChanged().post() // VoiceOver starts again at the title
            }
        }
    }

    private func seen() {
        Analytics.track(.onboardingPageSeen(pages[index].rawValue))
        if pages[index] == .reminders { Analytics.track(.reminderPromptShown) }
        if isLast { UserDefaults.standard.set(true, forKey: Self.seenKey) }
    }

    // MARK: The pages

    @ViewBuilder private func page(_ page: Page, at place: Int, size: CGSize) -> some View {
        let stage = Stage(slam: slams[place], size: size, words: words.count < pages.count ? nil : words.values.max(), arrived: place > 0 || opening.leaving)
        Group {
            switch page {
            case .pick:
                IntroPage(title: .onboardingPickTitle, text: .onboardingPickText, stage: stage) {
                    HalfCourt {
                        Result(title: .onboardingWins, text: .onboardingWinsText)
                    } right: {
                        Result(title: .onboardingLoses, text: .onboardingLosesText)
                    } back: {
                        Result(title: .onboardingNoPick, text: .onboardingNoPickText)
                    } beside: {
                        Text(.onboardingLock).font(.footnote).fixedSize(horizontal: false, vertical: true)
                    }
                }
            case .once:
                IntroPage(title: .onboardingOnceTitle, text: .onboardingOnceText, stage: stage) {
                    VStack(spacing: 0) {
                        RunRow(round: "1er tour", player: .onboardingYourPlayer, result: .shellResultWon)
                        Chalk()
                        RunRow(round: "Finale", player: .onboardingSamePlayer, line: .tournamentUsedAt(round: roundName("1er tour")), out: true).background(.shade)
                    }
                    .pane()
                }
            case .win:
                let slam = Category.grandSlam
                IntroPage(title: .onboardingWinTitle, text: .onboardingWinText, stage: stage) {
                    HalfCourt {
                        Points(what: roundName("1er tour"), points: slam.roundPoints(idx: 1, lastIdx: 7))
                    } right: {
                        Points(what: roundName("Finale"), points: slam.roundPoints(idx: 7, lastIdx: 7))
                    } back: {
                        Points(what: String(localized: .onboardingSlamWon), points: slam.bonusPoints)
                    } beside: {
                        Text(.onboardingPointsFor).font(.footnote).fixedSize(horizontal: false, vertical: true)
                    }
                }
            case .season:
                IntroPage(title: .onboardingSeasonTitle, text: .onboardingSeasonText, stage: stage, tour: TourDemo(near: abs(index - place) < 2, shown: index == place, stop: $stop)) {
                    VStack(spacing: Space.header) {
                        // Where the route is; and where it goes, which comes up in its turn.
                        ForEach(stage.small ? [stop] : [stop, (stop + 1) % DemoTour.pins.count], id: \.self) { place in
                            DemoCard(tournament: DemoTour.pins[place].tournament).opacity(place == stop ? 1 : 0.5).transition(.arrive)
                        }
                    }
                }
            case .reminders:
                IntroPage(title: .reminderTitle, text: .onboardingReminderText, stage: stage) {
                    ReminderBanner(slam: slams[place], shown: index == place)
                }
            }
        }
        .environment(\.theme, Theme[slams[place]])
        .onPreferenceChange(WordsHeight.self) { words[place] = $0 }
        .accessibilityHidden(place != index)
    }

    // MARK: The buttons

    /// The same two at the same place on every page. The first turns yellow when there is something to do.
    private var controls: some View {
        let asks = pages[index] == .reminders
        return VStack(spacing: Space.card) {
            Dots(count: pages.count, scroll: scroll)
            VStack(spacing: 4) {
                PrimaryButton(title: asks ? .reminderYes : isLast ? .welcomeSubmit : .pickNext, style: isLast ? .primary : .secondary) {
                    if !isLast { show(index + 1) } else if scroll.still { asks ? ask() : finish("already_answered") }
                }
                Button { asks ? notNow() : skip() } label: {
                    Text(asks ? .reminderNotNow : .onboardingSkip).font(.body.weight(.semibold)).foregroundStyle(.quiet)
                        .frame(maxWidth: .infinity, minHeight: 44).contentShape(.rect)
                }
                .buttonStyle(.pressable)
                .disabled(asking)
                .opacity(isLast && !asks ? 0 : 1)
            }
            .animation(.arrive, value: index)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge) // they never take the room of the words
        .padding(.horizontal, Space.card)
        .padding(.top, Space.item)
    }

    private func show(_ page: Int) { withAnimation(reduceMotion ? .arrive : .smooth(duration: 0.55)) { current = page } }

    private func skip() {
        Analytics.track(.onboardingSkipped(page: pages[index].rawValue))
        show(pages.count - 1)
    }

    private func ask() {
        guard !asking else { return }
        asking = true
        Task {
            await reminders.ask()
            finish(reminders.permission == .authorized ? "allowed" : "denied")
        }
    }

    private func notNow() {
        guard scroll.still else { return } // a second tap on "Skip"
        Analytics.track(.reminderPromptAnswered("not_now"))
        finish("not_now")
    }

    private func finish(_ reminders: String) {
        Analytics.track(.onboardingFinished(reminders: reminders))
        done()
    }
}

/// Where the pages are: 0 on the first, 1.5 halfway from the second to the third.
@Observable
private final class Scroll {
    var at = 0.0
    var still = true
}

// MARK: - A page

/// What a page has to show its stadium.
private struct Stage {
    let slam: Theme.ID
    let size: CGSize
    /// The highest words of all the pages; nil until they are known.
    let words: CGFloat?
    let arrived: Bool

    /// The same on every page, so that the titles stay at the same height: the words first, the stadium takes what is left.
    /// When that is too little, with large text, the page scrolls.
    var height: CGFloat { max(size.height * 0.34, min(size.width * 0.78, size.height - (words ?? 0))) }
    var scrolls: Bool { height + (words ?? 0) > size.height + 1 }
    var small: Bool { size.height < 600 }
}

private struct WordsHeight: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// A stadium, a title, one or two lines, and what they mean.
private struct IntroPage<Visual: View>: View {
    let title, text: LocalizedStringResource
    let stage: Stage
    /// In the place of the stadium.
    var tour: TourDemo?
    @ViewBuilder let visual: Visual
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(Opening.self) private var opening

    var body: some View {
        let width = stage.size.width, still = reduceMotion
        ScrollView {
            VStack(spacing: 0) {
                stadium
                    .visualEffect { [still] stadium, page in
                        let away = still ? 0 : page.frame(in: .scrollView(axis: .horizontal)).minX / width
                        return stadium.scaleEffect(1 - 0.3 * min(1, abs(away)))
                    }
                words.background { GeometryReader { Color.clear.preference(key: WordsHeight.self, value: $0.size.height) } }
            }
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .scrollEdgeEffectHidden(true, for: .all)
        .scrollClipDisabled()
        .mask {
            // Words that scroll sink above the buttons.
            VStack(spacing: 0) {
                Color.black
                if stage.scrolls { LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 28) }
            }
            .padding(.top, -200).padding(.horizontal, -width)
        }
        .visualEffect { [still] content, page in
            // Reduce Motion: nothing slides, a page fades into the next.
            let x = still ? page.frame(in: .scrollView(axis: .horizontal)).minX : 0
            return content.offset(x: -x).opacity(1 - min(1, 2 * abs(x) / width))
        }
    }

    private var stadium: some View {
        ZStack {
            if let tour {
                tour
            } else if stage.words != nil {
                let place = ArenaPlace(arena: Arena(court: stage.slam), points: stage.height / 0.79, degrees: 0, x: 0, y: stage.height / 2, fromMiddle: true)
                ArenaView(place: place, mood: ArenaMood(night: false, dark: false))
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { if !opening.leaving { opening.land(in: $0) } }
            }
        }
        .frame(width: stage.size.width, height: stage.height)
        .scaleEffect(stage.arrived || reduceMotion ? 1 : 1.35)
        .opacity(stage.arrived ? 1 : 0)
    }

    private var words: some View {
        VStack(spacing: 0) {
            VStack(spacing: stage.small ? 6 : Space.header) {
                CardTitle(name: String(localized: title), size: stage.small ? 42 : 46).accessibilityAddTraits(.isHeader)
                Text(text).font(stage.small ? .body : .title3).fixedSize(horizontal: false, vertical: true)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 8)
            .padding(.top, stage.small ? 8 : Space.card).padding(.bottom, stage.small ? 14 : 20)
            .rising(1, stage.arrived)
            visual.rising(2, stage.arrived)
        }
        .padding(.horizontal, Space.card)
        .padding(.bottom, stage.small ? 8 : Space.card)
    }
}

private extension View {
    /// Comes up into its place as the opening leaves, one after the other.
    func rising(_ order: Double, _ arrived: Bool) -> some View { modifier(Rising(order: order, arrived: arrived)) }
}

private struct Rising: ViewModifier {
    let order: Double
    let arrived: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(arrived ? 1 : 0)
            .offset(y: arrived || reduceMotion ? 0 : 24)
            .animation(.smooth(duration: 0.5).delay(0.08 * order), value: arrived)
    }
}

/// The floors of the courts, each one fading in over the one before. They do not move. Once the opening has played, they are
/// drawn ahead, one at a time, between two movements.
private struct Floors: View {
    let slams: [Theme.ID]
    let scroll: Scroll
    let ready: Bool
    @State private var drawn = 1

    var body: some View {
        ZStack {
            ForEach(Array(slams.enumerated()), id: \.offset) { place, slam in
                if place < drawn || scroll.at > Double(place - 1) {
                    Court().environment(\.theme, Theme[slam]).opacity(place == 0 ? 1 : min(1, max(0, scroll.at - Double(place - 1))))
                }
            }
        }
        .task(id: ready) {
            while ready, drawn < slams.count, (try? await Task.sleep(for: .seconds(0.5))) != nil { if scroll.still { drawn += 1 } }
        }
    }
}

private struct Dots: View {
    let count: Int
    let scroll: Scroll

    var body: some View {
        HStack(spacing: 7) {
            ForEach(0..<count, id: \.self) { place in
                let near = max(0, 1 - abs(scroll.at - Double(place)))
                Capsule().fill(.white.opacity(0.35 + 0.65 * near)).frame(width: 7 + 13 * near, height: 7)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - What the pages show

/// In a box of the court: what happens, then what it does.
private struct Result: View {
    let title, text: LocalizedStringResource

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.display(28, relativeTo: .title2)).textCase(.uppercase)
            Text(text).font(.subheadline).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// What a round or the tournament brings.
private struct Points: View {
    let what: String
    let points: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(what).font(.headline)
            Text(verbatim: "+\(String(localized: .stakePts(n: String(points))))").font(.display(40, relativeTo: .title)).textCase(.uppercase)
                .padding(.vertical, -4) // the font's own air
        }
        .accessibilityElement(children: .combine)
    }
}

/// A round of a run, as in "My picks", for a player who is not known yet.
private struct RunRow: View {
    let round: String
    let player: LocalizedStringResource
    var line: LocalizedStringResource?
    var result: LocalizedStringResource?
    var out = false

    var body: some View {
        AdaptiveStack(spacing: Space.item) {
            HStack(spacing: Space.item) {
                Text(roundShort(round)).font(.display(30, relativeTo: .title2)).frame(minWidth: 44, alignment: .leading)
                FlagDisc(player: nil, size: 38)
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(player).font(.headline).strikethrough(out)
                if let line { Text(line).font(.footnote) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let result { Text(result).font(.subheadline.weight(.semibold)) }
        }
        .opacity(out ? 0.75 : 1)
        .padding(.horizontal, Space.card).padding(.vertical, Space.row)
        .accessibilityElement(children: .combine)
    }
}

/// The stops of the demo: the biggest tournaments of the calendar, after the one that opens it.
private enum DemoTour {
    static let stops: [Tournament] = [
        stop("Brisbane International", 1, 4, nil, .atp250, "AUS"), stop("Australian Open", 1, 17, .ao, .grandSlam, "AUS"),
        stop("BNP Paribas Open", 3, 3, .indianwells, .masters1000, "USA"), stop("Miami Open", 3, 17, .miami, .masters1000, "USA"),
        stop("Rolex Monte-Carlo Masters", 4, 4, .montecarlo, .masters1000, "MON"), stop("Mutua Madrid Open", 4, 21, .madrid, .masters1000, "ESP"),
        stop("Internazionali BNL d'Italia", 5, 5, .rome, .masters1000, "ITA"), stop("Roland-Garros", 5, 23, .clay, .grandSlam, "FRA"),
        stop("Wimbledon", 6, 28, .wimbledon, .grandSlam, "GBR"), stop("US Open", 8, 29, .usopen, .grandSlam, "USA"),
        stop("Shanghai Masters", 10, 6, .shanghai, .masters1000, "CHN"), stop("Rolex Paris Masters", 11, 1, .paris, .masters1000, "FRA"),
    ]
    static let pins: [GlobePin] = stops.compactMap { stop in
        Place.of(stop, name: stop.name).map { GlobePin(id: stop.id, point: $0, name: $0.name, tournament: stop, kind: .done) }
    }

    private static func stop(_ name: String, _ month: Int, _ day: Int, _ court: Theme.ID?, _ category: Category, _ country: String) -> Tournament {
        Tournament(
            id: UUID(), name: name, tour: "ATP", drawSize: 32, status: .registration,
            startsAt: Calendar.current.date(from: DateComponents(year: 2027, month: month, day: day, hour: 12)), theme: court?.rawValue,
            lateJoin: false, test: false, category: category, country: country, players: []
        )
    }
}

/// The Season page playing by itself: a route through the year, in the order of the calendar.
private struct TourDemo: View {
    /// The next page or this one: the map is made ahead, and only then.
    let near: Bool
    let shown: Bool
    @Binding var stop: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let pins = DemoTour.pins
        GeometryReader { space in
            // Apple's credit needs a ball of a certain size: on a small iPhone the whole picture is made at that size, then reduced.
            let scale = min(1, space.size.height / 260)
            if near {
                // Reduce Motion: the whole route at once, seen from Europe where it ends.
                GlobeView(pins: pins, route: pins.map(\.id), done: reduceMotion ? pins.count : stop, chosen: reduceMotion ? nil : pins[stop].id, draws: true)
                    .frame(width: space.size.width / scale, height: space.size.height / scale)
                    .scaleEffect(scale, anchor: .topLeading)
                    .transition(.opacity)
            }
        }
        .task(id: shown) {
            if reduceMotion { stop = pins.count - 1 }
            guard shown, !reduceMotion else { return }
            while (try? await Task.sleep(for: .seconds(2.6))) != nil { withAnimation(.arrive) { stop = (stop + 1) % pins.count } }
        }
    }
}

/// The tournament where the route is, as the card of the Tournaments tab; a Grand Slam is no taller than the others.
private struct DemoCard: View {
    let tournament: Tournament

    private var surface: LocalizedStringResource {
        switch Arena(tournament).court.surface { case .hard: .tourHard; case .clay: .tourClay; case .grass: .tourGrass }
    }

    var body: some View {
        let facts = CardFacts(tournament, list: TournamentList(tournaments: [], mine: [:], openRound: [:], lastPicks: [:]), now: .now)
        // Beside the words for a Grand Slam too, as for a Masters 1000.
        let low = Tournament(
            id: tournament.id, name: tournament.name, tour: tournament.tour, drawSize: tournament.drawSize, status: tournament.status, startsAt: nil,
            theme: tournament.theme, lateJoin: false, test: false, category: .masters1000, country: tournament.country, players: []
        )
        HStack(spacing: 12) {
            CardFigure(facts: facts)
            VStack(alignment: .leading, spacing: 2) {
                CardTitle(name: facts.name, size: 25)
                HStack(spacing: 6) {
                    CategoryChip(tournament: tournament)
                    Text(surface).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 6).padding(.leading, 14).padding(.trailing, ArenaPlace.wordsRight)
        .frame(maxWidth: .infinity, minHeight: ArenaPlace.cardHeight)
        .background { CardSurface(shape: .card).overlay(alignment: .top) { ArenaView(place: .of(low, .regular), mood: ArenaMood(night: false, dark: false)) } }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge) // beside a stadium, the words have no more room
        .environment(\.theme, tournament.court)
        .accessibilityElement(children: .ignore)
        .accessibilityHidden(true) // it changes by itself: the page says it in words
    }
}

/// The reminder as iOS shows it, without the time of a real lock. It comes down when its page does.
private struct ReminderBanner: View {
    let slam: Theme.ID
    let shown: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: Space.item) {
            AppIconImage(slam: .chosenIcon, size: 40)
            VStack(alignment: .leading, spacing: 0) {
                Text(slam.slamName).font(.subheadline.weight(.semibold))
                Text(verbatim: roundName("1er tour")).font(.subheadline.weight(.semibold))
                Text(sentence).font(.subheadline).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .pane(.rect(cornerRadius: 26, style: .continuous))
        .offset(y: shown || reduceMotion ? 0 : -20)
        .opacity(shown ? 1 : 0)
        .animation(.smooth(duration: 0.5).delay(shown ? 0.35 : 0), value: shown)
        .accessibilityElement(children: .combine)
    }

    /// "You still need a player for this round."
    private var sentence: String {
        let text = String(localized: .reminderToday(""))
        return text.firstIndex(of: ".").map { String(text[...$0]) } ?? text
    }
}

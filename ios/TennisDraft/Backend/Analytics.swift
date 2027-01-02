import PostHog
import SwiftUI

/// Same PostHog project and events as the website (src/lib/analytics.ts), with `platform: ios` on everything.
/// Debug builds send nothing.
enum Analytics {
    enum Event {
        case signedUp
        case tournamentJoined(Tournament)
        case pickMade(Tournament, Round, isChange: Bool)
        case leagueCreated
        /// "code" typed in, or invitation "link".
        case leagueJoined(via: String)
        /// The contact address: "email" written to, or "copy".
        case sponsorContactClicked(via: String)
        /// Only in the app: "See the globe" of the profile.
        case globeOpened
        /// Only in the app: the Slam whose icon the player chose.
        case appIconChanged(court: Theme.ID)
        /// Only in the app: the notifications. The answer is "allowed", "denied" or "not_now"; the switch "join", "picks" or "results"; and what was
        /// opened "join", "draw", "pick" or "result", without a tournament when it was about several.
        case reminderPromptShown
        case reminderPromptAnswered(String)
        case reminderToggled(kind: String, on: Bool)
        case reminderOpened(kind: String, tournament: UUID?)
        /// Only in the app: the first launch (`IntroView`). Its pages are "pick", "once", "win", "season" and "reminders"; it ends with the
        /// answer to the reminder, or "already_answered" when iOS had it before.
        case onboardingStarted
        case onboardingPageSeen(String)
        case onboardingSkipped(page: String)
        case onboardingFinished(reminders: String)
        /// Only in the app: a stop of my season, from the "globe", a "swipe" of the cards, the "line" of the season, the "year" or what is "next".
        case seasonStopChosen(via: String)
        /// Only in the app: the tournament to try in How to play (`TryIt`). Started is the first player chosen.
        case tryStarted
        case tryRoundPlayed(round: String, won: Bool)
        case tryFinished(champion: Bool, points: Int)

        var name: String {
            switch self {
            case .signedUp: "signed_up"
            case .tournamentJoined: "tournament_joined"
            case .pickMade: "pick_made"
            case .leagueCreated: "league_created"
            case .leagueJoined: "league_joined"
            case .sponsorContactClicked: "sponsor_contact_clicked"
            case .globeOpened: "globe_opened"
            case .appIconChanged: "app_icon_changed"
            case .reminderPromptShown: "reminder_prompt_shown"
            case .reminderPromptAnswered: "reminder_prompt_answered"
            case .reminderToggled: "reminder_toggled"
            case .reminderOpened: "reminder_opened"
            case .onboardingStarted: "onboarding_started"
            case .onboardingPageSeen: "onboarding_page_seen"
            case .onboardingSkipped: "onboarding_skipped"
            case .onboardingFinished: "onboarding_finished"
            case .seasonStopChosen: "season_stop_chosen"
            case .tryStarted: "try_started"
            case .tryRoundPlayed: "try_round_played"
            case .tryFinished: "try_finished"
            }
        }

        var properties: [String: Any] {
            switch self {
            case .signedUp, .leagueCreated, .globeOpened, .reminderPromptShown, .onboardingStarted, .tryStarted: [:]
            case .leagueJoined(let via), .sponsorContactClicked(let via), .seasonStopChosen(let via): ["via": via]
            case .appIconChanged(let court): ["court": court.rawValue]
            case .reminderPromptAnswered(let answer): ["answer": answer]
            case .reminderToggled(let kind, let on): ["kind": kind, "on": on]
            case .reminderOpened(let kind, let id): ["kind": kind].merging(id.map { ["tournament_id": $0.uuidString.lowercased()] } ?? [:]) { $1 }
            case .onboardingPageSeen(let page), .onboardingSkipped(let page): ["page": page]
            case .onboardingFinished(let reminders): ["reminders": reminders]
            case .tryRoundPlayed(let round, let won): ["round_name": round, "won": won]
            case .tryFinished(let champion, let points): ["result": champion ? "champion" : "out", "points": points]
            case .tournamentJoined(let t): ["tournament_id": t.id.uuidString.lowercased(), "tournament_name": t.name, "category": t.category.rawValue]
            case .pickMade(let t, let round, let isChange): ["tournament_id": t.id.uuidString.lowercased(), "round_name": round.name, "is_change": isChange]
            }
        }
    }

    #if DEBUG
    private static let enabled = false
    #else
    private static let enabled = true
    #endif

    static func start() {
        guard enabled else { return }
        let config = PostHogConfig(projectToken: Backend.postHogKey, host: "https://eu.i.posthog.com")
        config.captureApplicationLifecycleEvents = true
        config.captureScreenViews = false // SwiftUI screens are named with `trackScreen`
        config.captureElementInteractions = false
        config.sessionReplay = false
        config.surveys = false
        config.preloadFeatureFlags = false
        config.rageClickConfig.enabled = false
        config.setBeforeSend { event in
            event.properties["platform"] = "ios"
            return event
        }
        PostHogSDK.shared.setup(config)
    }

    static func identify(_ profile: Profile) {
        guard enabled else { return }
        PostHogSDK.shared.identify(
            profile.id.uuidString.lowercased(), // the website's id for the same player
            userProperties: ["username": profile.username, "is_admin": profile.isAdmin]
        )
    }

    static func reset() {
        guard enabled else { return }
        PostHogSDK.shared.reset()
    }

    static func track(_ event: Event) {
        guard enabled else { return }
        PostHogSDK.shared.capture(event.name, properties: event.properties)
    }

    static func screen(_ name: String) {
        guard enabled else { return }
        PostHogSDK.shared.screen(name)
    }
}

extension View {
    /// Sends a screen view each time this screen appears.
    func trackScreen(_ name: String) -> some View {
        onAppear { Analytics.screen(name) }
    }
}

import Supabase
import SwiftUI
import UserNotifications

/// The notifications: a tournament to join, a player to pick, a result. The server decides and sends
/// (supabase/migrations/0026_notifications.sql); the app asks for permission, gives its token with what the player wants, and opens what is
/// tapped. It is the app delegate because iOS gives the token to nobody else. SwiftUI puts it in the environment.
@Observable
final class Reminders: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    /// The three switches of Settings.
    enum Choice: String, CaseIterable {
        case join, picks, results

        /// The server's names.
        fileprivate var kinds: [String] {
            switch self {
            case .join: ["join"]
            case .picks: ["draw", "pick"]
            case .results: ["result"]
            }
        }
    }

    /// This player can get notifications. False too while the database knows nothing about them: the app then shows none of this.
    private(set) var open = false
    /// False while the database has migration 0025 only: there is the pick reminder, and nothing to choose.
    private(set) var hasChoices = false
    private(set) var permission = UNAuthorizationStatus.notDetermined
    /// What the player chose in Settings, on this phone. Everything at first, or nothing for who had turned the pick reminder off ("reminders").
    private var wanted: Set<Choice> = {
        if let saved = UserDefaults.standard.stringArray(forKey: "notifications") { return Set(saved.compactMap(Choice.init)) }
        return UserDefaults.standard.object(forKey: "reminders") as? Bool == false ? [] : Set(Choice.allCases)
    }() {
        didSet { UserDefaults.standard.set(wanted.map(\.rawValue), forKey: "notifications") }
    }

    private static let tokenKey = "push-token"
    private static let offeredKey = "reminders-offered"

    func isOn(_ choice: Choice) -> Bool { permission == .authorized && wanted.contains(choice) }
    /// Offered once, before iOS asks its own question.
    var canOffer: Bool { open && permission == .notDetermined && !UserDefaults.standard.bool(forKey: Self.offeredKey) }

    /// At launch and on coming back to the app: the permission, the time zone or the token may have changed.
    func refresh() async {
        do {
            open = try await supabase.rpc("notifications_open").execute().value
            hasChoices = true
        } catch let error as PostgrestError where error.code == "PGRST202" { // no such function
            hasChoices = false
            if let answer: Bool = try? await supabase.rpc("reminders_open").execute().value { open = answer }
        } catch {} // no network: as it was
        await readPermission()
        if open, permission == .authorized, !wanted.isEmpty { UIApplication.shared.registerForRemoteNotifications() }
    }

    func readPermission() async {
        permission = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    func offered() {
        UserDefaults.standard.set(true, forKey: Self.offeredKey)
        Analytics.track(.reminderPromptShown)
    }

    /// iOS asks its question, once in the life of the app.
    func ask() async {
        let allowed = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
        Analytics.track(.reminderPromptAnswered(allowed ? "allowed" : "denied"))
        await refresh()
    }

    /// A switch in Settings. The first one turned on brings the question of iOS, and the others with it.
    func turn(_ choice: Choice, on: Bool) async {
        if !hasChoices { wanted = on ? Set(Choice.allCases) : [] } else if on { wanted.insert(choice) } else { wanted.remove(choice) }
        Analytics.track(.reminderToggled(kind: choice.rawValue, on: on))
        if wanted.isEmpty { await Self.stop() } else if permission == .notDetermined { await ask() } else { await refresh() }
    }

    /// This phone gets no more notifications. Without a network, iOS alone stops them, and Apple then tells the server.
    static func stop() async {
        UIApplication.shared.unregisterForRemoteNotifications()
        guard let token = UserDefaults.standard.string(forKey: tokenKey) else { return }
        UserDefaults.standard.removeObject(forKey: tokenKey)
        let call = Task { _ = try? await supabase.rpc("unregister_push_device", params: ["p_token": token]).execute() }
        let limit = Task { try await Task.sleep(for: .seconds(3)); call.cancel() } // signing out does not wait for a slow network
        await call.value
        limit.cancel()
    }

    // MARK: What iOS tells

    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self // before the launch ends, or the tap that opened the app is lost
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken data: Data) {
        let token = data.map { String(format: "%02x", $0) }.joined()
        UserDefaults.standard.set(token, forKey: Self.tokenKey)
        Task {
            _ = try? await supabase.rpc("register_push_device", params: Phone(
                p_token: token, p_environment: Self.environment,
                p_language: Locale.current.identifier(.bcp47), p_time_zone: TimeZone.current.identifier,
                p_wants: hasChoices ? wanted.flatMap(\.kinds) : nil
            )).execute()
        }
    }

    /// What `register_push_device` takes. Without `p_wants`, which is then not sent at all, it is the function of migration 0025.
    private nonisolated struct Phone: Encodable {
        let p_token, p_environment, p_language, p_time_zone: String
        let p_wants: [String]?
    }

    // With completion handlers, not `async`: that version answers iOS off the main thread, and the app crashes.

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
        done([.banner, .list, .sound])
    }

    /// A tap opens the tournament, the way a link of the website does, or the Tournaments tab when it is about several.
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler done: @escaping () -> Void) {
        let info = response.notification.request.content.userInfo
        let id = (info["tournament_id"] as? String).flatMap(UUID.init)
        Analytics.track(.reminderOpened(kind: info["kind"] as? String ?? "pick", tournament: id))
        UserDefaults.standard.set(id.map(WebLink.url(tournament:)) ?? WebLink.tournaments, forKey: WebLink.pendingKey)
        done()
    }

    /// Which of Apple's two servers knows this phone: "sandbox" for a build run from Xcode, "production" for TestFlight and the
    /// App Store. The provisioning profile says it; an App Store build has none.
    private static let environment: String = {
        #if targetEnvironment(simulator)
        return "sandbox"
        #else
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"), let data = try? Data(contentsOf: url) else { return "production" }
        return String(decoding: data, as: UTF8.self).contains(/<key>aps-environment<\/key>\s*<string>development</) ? "sandbox" : "production"
        #endif
    }()
}

extension View {
    /// Explains the notifications, then iOS asks. "Not now" and the swipe down leave it to Settings.
    func offersReminders(_ shown: Binding<Bool>) -> some View { modifier(RemindersOffer(shown: shown)) }
}

private struct RemindersOffer: ViewModifier {
    @Binding var shown: Bool
    @State private var accepted = false
    @Environment(Reminders.self) private var reminders

    func body(content: Content) -> some View {
        content.sheet(isPresented: $shown) {
            if accepted { Task { await reminders.ask() } } else { Analytics.track(.reminderPromptAnswered("not_now")) }
        } content: {
            ConfirmSheet(
                title: String(localized: reminders.hasChoices ? .notificationsOfferTitle : .reminderTitle),
                message: String(localized: reminders.hasChoices ? .notificationsOffer : .reminderOffer), confirm: .reminderYes, cancel: .reminderNotNow
            ) { accepted = true }
            .onAppear { reminders.offered() }
        }
    }
}

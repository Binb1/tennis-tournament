import Supabase
import SwiftUI
import UserNotifications

/// The pick reminder: a push about 3 hours before a round locks, for a player who has nobody for it. The server decides and
/// sends (supabase/migrations/0025_reminders.sql); the app asks for permission, gives its token, and opens what is tapped.
/// It is the app delegate because iOS gives the token to nobody else. SwiftUI puts it in the environment.
@Observable
final class Reminders: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    /// This player can get reminders. False too while the database knows nothing about them: the app then shows none of this.
    private(set) var open = false
    private(set) var permission = UNAuthorizationStatus.notDetermined
    /// The player's choice in Settings, on this phone.
    private var wanted = UserDefaults.standard.object(forKey: "reminders") as? Bool ?? true {
        didSet { UserDefaults.standard.set(wanted, forKey: "reminders") }
    }

    private static let tokenKey = "push-token"
    private static let offeredKey = "reminders-offered"

    var isOn: Bool { permission == .authorized && wanted }
    /// Offered once, before iOS asks its own question.
    var canOffer: Bool { open && permission == .notDetermined && !UserDefaults.standard.bool(forKey: Self.offeredKey) }

    /// At launch and on coming back to the app: the permission, the time zone or the token may have changed.
    func refresh() async {
        if let answer: Bool = try? await supabase.rpc("reminders_open").execute().value { open = answer }
        await readPermission()
        if open, isOn { UIApplication.shared.registerForRemoteNotifications() }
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

    /// The toggle in Settings.
    func turn(on: Bool) async {
        wanted = on
        Analytics.track(.reminderToggled(on: on))
        if !on { await Self.stop() } else if permission == .notDetermined { await ask() } else { await refresh() }
    }

    /// This phone gets no more reminders. Without a network, iOS alone stops them, and Apple then tells the server.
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
            _ = try? await supabase.rpc("register_push_device", params: [
                "p_token": token, "p_environment": Self.environment,
                "p_language": Locale.current.identifier(.bcp47), "p_time_zone": TimeZone.current.identifier,
            ]).execute()
        }
    }

    // With completion handlers, not `async`: that version answers iOS off the main thread, and the app crashes.

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
        done([.banner, .list, .sound])
    }

    /// A tap opens the tournament, the way a link of the website does.
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler done: @escaping () -> Void) {
        if let id = (response.notification.request.content.userInfo["tournament_id"] as? String).flatMap(UUID.init) {
            Analytics.track(.reminderOpened(tournament: id))
            UserDefaults.standard.set(WebLink.url(tournament: id), forKey: WebLink.pendingKey)
        }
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
    /// Explains the reminder, then iOS asks. "Not now" and the swipe down leave it to Settings.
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
            ConfirmSheet(title: String(localized: .reminderTitle), message: String(localized: .reminderOffer), confirm: .reminderYes, cancel: .reminderNotNow) {
                accepted = true
            }
            .onAppear { reminders.offered() }
        }
    }
}

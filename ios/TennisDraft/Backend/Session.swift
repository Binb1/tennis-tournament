import Foundation
import Supabase
import UIKit

/// Who is signed in. RootView shows the screen for `state`.
@Observable
final class Session {
    enum State: Equatable {
        case loading
        case signedOut
        /// Signed in, no profile yet: the player still has to choose a username.
        case onboarding(User)
        case signedIn(Profile)
        case deleted
        case failed(String)
    }

    private(set) var state = State.loading
    private var userID: UUID?

    /// Follows sign-in and sign-out for as long as the app runs.
    func listen() async {
        for await (event, session) in supabase.auth.authStateChanges {
            switch event {
            case .signedOut:
                Offline.clear()
                UIApplication.shared.unregisterForRemoteNotifications()
                Analytics.reset()
                userID = nil
                state = .signedOut
            case .initialSession, .signedIn, .userUpdated:
                guard let user = session?.user else {
                    state = .signedOut
                    continue
                }
                if user.id != userID { state = .loading }
                await loadProfile(of: user)
            default:
                break
            }
        }
    }

    /// Loads the profile again (after onboarding, or to retry).
    func reload() async {
        guard let user = supabase.auth.currentUser else { return state = .signedOut }
        await loadProfile(of: user)
    }

    func signOut() async {
        await Reminders.stop() // while the player is still signed in
        // This device only: the player stays signed in on the website.
        // Offline, the call fails but the local session is already gone.
        try? await supabase.auth.signOut(scope: .local)
    }

    private func loadProfile(of user: User) async {
        do {
            let rows: [Profile] = try await supabase.from("profiles")
                .select("id, username, is_admin, deleted_at").eq("id", value: user.id).execute().value
            userID = user.id
            guard let profile = rows.first else { return state = .onboarding(user) }
            Analytics.identify(profile)
            state = profile.deletedAt == nil ? .signedIn(profile) : .deleted
        } catch {
            state = .failed(errorText(error))
        }
    }
}

/// Supabase auth errors in the player's language, or the original message.
func authMessage(_ error: Error) -> String {
    switch (error as? AuthError)?.errorCode {
    case .invalidCredentials: String(localized: .authInvalidCredentials)
    case .userAlreadyExists, .emailExists: String(localized: .authEmailExists)
    case .weakPassword: String(localized: .authWeakPassword)
    case .overEmailSendRateLimit, .overRequestRateLimit: String(localized: .authRateLimit)
    default: errorText(error)
    }
}

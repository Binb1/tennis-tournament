import Foundation
import Supabase

/// The website's public client values: safe in the app, the database rules are the protection.
nonisolated enum Backend {
    static let supabaseURL = URL(string: "https://ofwcmfjpzxsjyklslxxj.supabase.co")!
    static let supabaseKey = "sb_publishable_gdQD4MebQJybecAtGQQLQA_7AWTNKqo"
    static let postHogKey = "phc_m9SW5gFFF2HzYcL2YPdBz7bhNGS6UWuXLpF5nNgfEqMv"
    /// Links in e-mails (confirm the account, new password) open the website.
    static let website = URL(string: "https://tennisdraft.com")!
}

/// The app's one Supabase client. It keeps the session in the Keychain and refreshes it.
nonisolated let supabase = SupabaseClient(
    supabaseURL: Backend.supabaseURL,
    supabaseKey: Backend.supabaseKey,
    options: SupabaseClientOptions(
        auth: .init(
            // The website finishes the e-mail links, so they must carry the session themselves.
            // With the SDK's default (.pkce) only this app could finish them.
            flowType: .implicit,
            emitLocalSessionAsInitialSession: true
        ),
        // Reads fall back on their last answer when the network fails (see Offline).
        global: .init(session: OfflineReads.session)
    )
)

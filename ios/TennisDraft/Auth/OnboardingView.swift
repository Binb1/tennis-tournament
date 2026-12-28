import Supabase
import SwiftUI

/// First visit: choose a username (src/pages/Welcome.tsx). The rest is optional.
struct OnboardingView: View {
    let user: User
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    @State private var username = ""
    @State private var x = ""
    @State private var instagram = ""
    @State private var ranking = ""
    @State private var region = ""
    @State private var city = ""
    @State private var country = Bundle.main.preferredLocalizations.first == "fr" ? "France" : ""
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        CourtPage {
            PageTitle(eyebrow: .welcomeEyebrow, title: String(localized: .welcomeTitle))
            CourtField(label: .welcomeUsername, hint: .welcomeUsernameHint) {
                TextField(.welcomeUsername, text: $username, prompt: Text(verbatim: ""))
                    .textContentType(.nickname)
                    .autocorrectionDisabled()
            }
            handle("X (Twitter)", $x)
            handle("Instagram", $instagram)
            Text(.welcomeSocialsHint).font(.caption).opacity(0.8)
            ChalkLine().opacity(0.6)
            Text(.welcomePrivateNote).font(.subheadline).opacity(0.85)
            field(.welcomeRanking, $ranking, prompt: .welcomeRankingPlaceholder)
            field(.welcomeRegion, $region).textContentType(.addressState)
            field(.welcomeCity, $city).textContentType(.addressCity)
            field(.welcomeCountry, $country).textContentType(.countryName)
            if let error { ErrorBanner(message: error) }
            PrimaryButton(title: .welcomeSubmit, busy: busy, action: submit)
        }
        .wordmarkBar()
        .toolbar { Button(.authSignOut) { Task { await session.signOut() } } }
        .trackScreen("welcome")
    }

    private func field(_ label: LocalizedStringResource, _ text: Binding<String>, prompt: LocalizedStringResource? = nil) -> some View {
        CourtField(label: label) {
            TextField(label, text: text, prompt: Text(prompt ?? "").foregroundStyle(theme.chalk.opacity(0.5)))
        }
    }

    private func handle(_ network: String, _ text: Binding<String>) -> some View {
        CourtField(label: "\(network)") {
            HStack(spacing: 4) {
                Text(verbatim: "@").opacity(0.7)
                TextField(network, text: text, prompt: Text(.welcomeOptional).foregroundStyle(theme.chalk.opacity(0.5)))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
        }
    }

    private func submit() {
        let name = username.trimmingCharacters(in: .whitespaces)
        let xHandle = normaliseHandle(x), instagramHandle = normaliseHandle(instagram)
        if !(3...30).contains(name.count) {
            error = String(localized: .welcomeUsernameLength)
        } else if let xHandle, !isValidHandle(xHandle) {
            error = String(localized: .socialsInvalidX)
        } else if let instagramHandle, !isValidHandle(instagramHandle) {
            error = String(localized: .socialsInvalidInstagram)
        } else {
            error = nil
            busy = true
            Task {
                await save(
                    ProfileRow(id: user.id, username: name, x_handle: xHandle, instagram_handle: instagramHandle),
                    PrivateRow(
                        id: user.id, email: user.email, ranking: ranking.trimmedOrNil, region: region.trimmedOrNil,
                        city: city.trimmedOrNil, country: country.trimmedOrNil ?? ""
                    )
                )
                busy = false
            }
        }
    }

    private func save(_ profile: ProfileRow, _ details: PrivateRow) async {
        do {
            try await supabase.from("profiles").upsert(profile, returning: .minimal).execute()
            try await supabase.from("profiles_private").upsert(details, returning: .minimal).execute()
            Analytics.track(.signedUp)
            await session.reload()
        } catch let error as PostgrestError where error.code == "23505" {
            self.error = String(localized: .welcomeUsernameTaken)
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// Rows as the database names them. Empty optionals are left out.
private nonisolated struct ProfileRow: Encodable {
    let id: UUID
    let username: String
    let x_handle: String?
    let instagram_handle: String?
}

private nonisolated struct PrivateRow: Encodable {
    let id: UUID
    let email: String?
    let ranking: String?
    let region: String?
    let city: String?
    /// Required column, which defaults to France: always sent, empty when unknown.
    let country: String
}

/// "@name" or a full profile link becomes "name"; nil when empty.
func normaliseHandle(_ input: String) -> String? {
    input.trimmingCharacters(in: .whitespaces)
        .replacing(/^(https?:\/\/)?(www\.|mobile\.|m\.)?(x|twitter|instagram)\.com\//.ignoresCase(), with: "")
        .prefix { !"/?#".contains($0) }
        .drop { $0 == "@" }
        .description.trimmedOrNil
}

func isValidHandle(_ handle: String) -> Bool {
    handle.wholeMatch(of: /[A-Za-z0-9_.]{1,30}/) != nil
}

extension String {
    var trimmedOrNil: String? {
        let text = trimmingCharacters(in: .whitespaces)
        return text.isEmpty ? nil : text
    }
}

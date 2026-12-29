import Supabase
import SwiftUI

/// Settings: what the website lets a player change (socials, the court), language, privacy, contact, sign out, delete.
struct SettingsView: View {
    let store: ProfileStore
    @Environment(Session.self) private var session
    @Environment(ThemeStore.self) private var themes
    @Environment(BlockedPlayers.self) private var blocked
    @Environment(\.openURL) private var openURL
    @State private var draft: MailDraft?
    @State private var confirmDelete = false
    @State private var deleting = false
    @State private var deleteError: String?

    var body: some View {
        @Bindable var themes = themes
        CourtList {
            Section {
                NavigationLink {
                    SocialsForm(store: store)
                } label: {
                    Text(store.xHandle == nil && store.instagramHandle == nil ? .profileAddSocials : .profileEditSocials).chevron()
                }
                NavigationLink { AppIconView() } label: { Text(.settingsAppIcon).chevron() }
                MenuRow(.themeSurface, selection: $themes.slam) {
                    Text(.themeDynamic).tag(Theme.ID?.none)
                    ForEach(ThemeStore.slams, id: \.id) { Text($0.id.slamName).tag(Theme.ID?.some($0.id)) }
                }
            } footer: {
                Text(.themeDynamicHint).foregroundStyle(.white)
            }
            Section {
                Button { openURL(URL(string: UIApplication.openSettingsURLString)!) } label: {
                    RowLabel(title: String(localized: .langLabel), value: language).foregroundStyle(.white)
                }
            } footer: {
                Text(.settingsLanguageHint).foregroundStyle(.white)
            }
            Section {
                NavigationLink(value: SeasonPage.rules) { Text(.pointsRules).chevron() }
                NavigationLink(value: SeasonPage.points) { Text(.seasonHowToScore).chevron() }
                NavigationLink { PrivacyView() } label: { Text(.loginPrivacyTitle).chevron() }
                Button { draft = MailDraft(isContact: true) } label: { RowLabel(title: String(localized: .sponsorContactTitle), value: Contact.email).foregroundStyle(.white) }
            }
            if !blocked.names.isEmpty {
                Section {
                    ForEach(blocked.names.sorted { $0.value < $1.value }, id: \.key) { id, name in
                        AdaptiveStack(spacing: Space.item) {
                            Text(name).font(.headline).frame(maxWidth: .infinity, alignment: .leading)
                            Button(.settingsUnblock) { blocked.unblock(id) }
                        }
                    }
                } header: {
                    CourtHeader(.settingsBlocked)
                } footer: {
                    Text(.settingsBlockedHint).foregroundStyle(.white)
                }
            }
            Section { RowLabel(title: String(localized: .settingsVersion), value: version) } header: {
                Wordmark().foregroundStyle(StadiumLook.cream).frame(width: 150).frame(maxWidth: .infinity).padding(.bottom, Space.header)
            }
            Section { SignOutButton() }
            if let deleteError { Section { Text(deleteError).foregroundStyle(.danger) } }
            Section {
                Button(role: .destructive) { confirmDelete = true } label: {
                    Text(.profileDeleteAccount).foregroundStyle(.danger)
                        .opacity(deleting ? 0 : 1)
                        .overlay { if deleting { ProgressView().tint(.white) } }
                }
                .disabled(deleting)
            }
        }
        .navigationTitle(.settingsTitle)
        .navigationBarTitleDisplayMode(.inline)
        .mailDraft($draft)
        .sheet(isPresented: $confirmDelete) {
            ConfirmSheet(
                title: String(localized: .profileDeleteTitle), message: String(localized: .profileDeleteText(name: String(localized: .commonDeletedUser))),
                confirm: .profileDelete, destructive: true
            ) { Task { await deleteAccount() } }
        }
        .trackScreen("settings")
    }

    /// The language the app is shown in.
    private var language: String {
        let code = Bundle.main.preferredLocalizations.first ?? "en"
        return Locale(identifier: code).localizedString(forLanguageCode: code)?.localizedCapitalized ?? code
    }

    private var version: String {
        let info = Bundle.main.infoDictionary
        return "\(info?["CFBundleShortVersionString"] as? String ?? "") (\(info?["CFBundleVersion"] as? String ?? ""))"
    }

    /// Only the confirmation sheet's Delete button calls this. The database erases the personal data, then the player is signed out.
    private func deleteAccount() async {
        deleting = true
        deleteError = nil
        do {
            try await supabase.rpc("delete_my_account").execute()
            await session.signOut()
        } catch {
            deleteError = dbError((error as? PostgrestError)?.message ?? errorText(error))
        }
        deleting = false
    }
}

/// The four icons of the app, one per Slam. iOS keeps the choice, and tells the player itself that the icon has changed.
private struct AppIconView: View {
    @State private var current = UIApplication.shared.alternateIconName
    @State private var failed = false

    var body: some View {
        CourtList {
            Section {
                ForEach(ThemeStore.slams.map(\.id), id: \.self) { slam in
                    let chosen = current == iconName(slam)
                    Button { Task { await choose(slam) } } label: {
                        HStack(spacing: Space.item) {
                            Image("AppIconPreview-\(slam.rawValue)")
                                .resizable()
                                .frame(width: 48, height: 48)
                                .clipShape(.rect(cornerRadius: 11))
                                .accessibilityHidden(true)
                            Text(slam.slamName).frame(maxWidth: .infinity, alignment: .leading)
                            if chosen { Image(systemName: "checkmark").fontWeight(.semibold).accessibilityHidden(true) }
                        }
                        .foregroundStyle(.white)
                    }
                    .accessibilityAddTraits(chosen ? .isSelected : [])
                }
            }
            if failed { Section { Text(.settingsAppIconError).foregroundStyle(.danger) } }
        }
        .navigationTitle(.settingsAppIcon)
        .navigationBarTitleDisplayMode(.inline)
        .trackScreen("app_icon")
    }

    /// Roland-Garros is the app's main icon, which has no name for iOS.
    private func iconName(_ slam: Theme.ID) -> String? { slam == .clay ? nil : "AppIcon-\(slam.rawValue)" }

    private func choose(_ slam: Theme.ID) async {
        guard current != iconName(slam) else { return }
        failed = false
        do {
            try await UIApplication.shared.setAlternateIconName(iconName(slam))
            Analytics.track(.appIconChanged(court: slam))
        } catch {
            failed = true
        }
        current = UIApplication.shared.alternateIconName
    }
}

private extension Theme.ID {
    /// The official name of a Slam.
    var slamName: LocalizedStringResource {
        switch self {
        case .clay: "Roland-Garros"
        case .usopen: "US Open"
        case .ao: .themeAo
        default: "Wimbledon"
        }
    }
}

/// Public X and Instagram handles: both replaced on save, an empty one removes it (Profile.tsx, SocialsEditor).
private struct SocialsForm: View {
    let store: ProfileStore
    @Environment(\.dismiss) private var dismiss
    @State private var x = ""
    @State private var instagram = ""
    @State private var saving = false
    @State private var error: String?

    var body: some View {
        CourtList {
            Section {
                HandleField(network: "X (Twitter)", text: $x)
                HandleField(network: "Instagram", text: $instagram)
            } footer: {
                Text(.profileSocialsHint).foregroundStyle(.white)
            }
            if let error { Section { Text(error).foregroundStyle(.danger) } }
            Section {
                PrimaryButton(title: .profileSave, busy: saving, action: save)
                    .onCourtRow()
            }
        }
        .navigationTitle(store.xHandle == nil && store.instagramHandle == nil ? .profileAddSocials : .profileEditSocials)
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .onAppear {
            x = store.xHandle ?? ""
            instagram = store.instagramHandle ?? ""
        }
    }

    private func save() {
        let x = normaliseHandle(x), instagram = normaliseHandle(instagram)
        if let x, !isValidHandle(x) { return error = String(localized: .socialsInvalidX) }
        if let instagram, !isValidHandle(instagram) { return error = String(localized: .socialsInvalidInstagram) }
        error = nil
        saving = true
        Task {
            do {
                try await store.saveSocials(x: x, instagram: instagram)
                dismiss()
            } catch {
                self.error = errorText(error)
            }
            saving = false
        }
    }
}

/// What the website says on the sign-up page about the data it keeps.
private struct PrivacyView: View {
    var body: some View {
        CourtList {
            Section { Text(.loginPrivacyBody) }
        }
        .navigationTitle(.loginPrivacyTitle)
        .navigationBarTitleDisplayMode(.inline)
        .trackScreen("privacy")
    }
}

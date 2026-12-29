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
                    Text(store.xHandle == nil && store.instagramHandle == nil ? .profileAddSocials : .profileEditSocials)
                }
                Picker(selection: $themes.slam) {
                    Text(.themeDynamic).tag(Theme.ID?.none)
                    ForEach(ThemeStore.slams, id: \.id) { Text(label(of: $0.id)).tag(Theme.ID?.some($0.id)) }
                } label: {
                    Text(.themeSurface)
                }
                .pickerStyle(.menu)
            } footer: {
                Text(.themeDynamicHint).courtText()
            }
            Section {
                Button { openURL(URL(string: UIApplication.openSettingsURLString)!) } label: {
                    RowLabel(title: String(localized: .langLabel), value: language).foregroundStyle(.white)
                }
            } footer: {
                Text(.settingsLanguageHint).courtText()
            }
            Section {
                NavigationLink(.pointsRules, value: SeasonPage.rules)
                NavigationLink(.seasonHowToScore, value: SeasonPage.points)
                NavigationLink { PrivacyView() } label: { Text(.loginPrivacyTitle) }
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
                    Text(.settingsBlockedHint).courtText()
                }
            }
            Section { RowLabel(title: String(localized: .settingsVersion), value: version) } header: {
                Wordmark().foregroundStyle(.white).frame(width: 150).frame(maxWidth: .infinity).padding(.bottom, Space.header)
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

    private func label(of slam: Theme.ID) -> LocalizedStringResource {
        switch slam {
        case .clay: "Roland-Garros"
        case .usopen: "US Open"
        case .ao: .themeAo
        default: "Wimbledon"
        }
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
                Text(.profileSocialsHint).courtText()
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
            Section { Text(.loginPrivacyBody).wholeHeight() }
        }
        .navigationTitle(.loginPrivacyTitle)
        .navigationBarTitleDisplayMode(.inline)
        .trackScreen("privacy")
    }
}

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
                .frame(minHeight: 44)
                Picker(selection: $themes.slam) {
                    Text(.themeDynamic).tag(Theme.ID?.none)
                    ForEach(ThemeStore.slams, id: \.id) { Text(label(of: $0.id)).tag(Theme.ID?.some($0.id)) }
                } label: {
                    Text(.themeSurface)
                }
                .pickerStyle(.menu)
                .frame(minHeight: 44)
            } footer: {
                Text(.themeDynamicHint).foregroundStyle(.quiet)
            }
            Section {
                Button { openURL(URL(string: UIApplication.openSettingsURLString)!) } label: {
                    RowLabel(title: String(localized: .langLabel), subtitle: String(localized: .settingsLanguageHint), value: language)
                }
            }
            Section {
                NavigationLink { RulesView().trackScreen("rules") } label: { Text(.pointsRules) }.frame(minHeight: 44)
                NavigationLink { PointsView().trackScreen("points") } label: { Text(.seasonHowToScore) }.frame(minHeight: 44)
                NavigationLink { PrivacyView() } label: { Text(.loginPrivacyTitle) }.frame(minHeight: 44)
                Button { draft = MailDraft() } label: { RowLabel(title: String(localized: .sponsorContactTitle), subtitle: Contact.email) }
            }
            if !blocked.names.isEmpty {
                Section {
                    ForEach(blocked.names.sorted { $0.value < $1.value }, id: \.key) { id, name in
                        AdaptiveStack(spacing: 12) {
                            Text(name).font(.headline).frame(maxWidth: .infinity, alignment: .leading)
                            Button(.settingsUnblock) { blocked.unblock(id) }
                        }
                        .frame(minHeight: 44)
                    }
                } header: {
                    CourtHeader(.settingsBlocked)
                } footer: {
                    Text(.settingsBlockedHint).foregroundStyle(.quiet)
                }
            }
            Section { LabeledContent(String(localized: .settingsVersion), value: version).frame(minHeight: 44) }
            Section { SignOutButton().frame(minHeight: 44) }
            if let deleteError { Section { Text(deleteError).foregroundStyle(.danger) } }
            Section {
                Button(role: .destructive) { confirmDelete = true } label: {
                    Text(.profileDeleteAccount).foregroundStyle(.danger)
                        .opacity(deleting ? 0 : 1)
                        .overlay { if deleting { ProgressView().tint(.white) } }
                }
                .disabled(deleting)
                .frame(minHeight: 44)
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
            deleteError = dbError((error as? PostgrestError)?.message ?? error.localizedDescription)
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
                handle("X (Twitter)", $x)
                handle("Instagram", $instagram)
            } footer: {
                Text(.profileSocialsHint).foregroundStyle(.quiet)
            }
            if let error { Section { Text(error).foregroundStyle(.danger) } }
            Section {
                PrimaryButton(title: .profileSave, busy: saving, action: save)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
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

    private func handle(_ network: String, _ text: Binding<String>) -> some View {
        LabeledContent(network) {
            HStack(spacing: 2) {
                Text(verbatim: "@").foregroundStyle(.quiet)
                TextField(network, text: text, prompt: Text(.profileOptional))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            .multilineTextAlignment(.leading)
        }
        .frame(minHeight: 44)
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
                self.error = error.localizedDescription
            }
            saving = false
        }
    }
}

/// What the website says on the sign-up page about the data it keeps.
private struct PrivacyView: View {
    var body: some View {
        CourtList {
            Section { Text(.loginPrivacyBody).rowPadding() }
        }
        .navigationTitle(.loginPrivacyTitle)
        .navigationBarTitleDisplayMode(.inline)
        .trackScreen("privacy")
    }
}

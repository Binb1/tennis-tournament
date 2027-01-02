import Supabase
import SwiftUI

/// Settings: what the website lets a player change (socials, the court), language, privacy, contact, sign out, delete.
struct SettingsView: View {
    let store: ProfileStore
    @Environment(Session.self) private var session
    @Environment(ThemeStore.self) private var themes
    @Environment(BlockedPlayers.self) private var blocked
    @Environment(Reminders.self) private var reminders
    @Environment(\.openURL) private var openURL
    @State private var draft: MailDraft?
    @State private var confirmDelete = false
    @State private var deleting = false
    @State private var deleteError: String?
    @Namespace private var zoom

    var body: some View {
        CourtList {
            Section {
                surfaces.onCourtRow()
            } header: {
                CourtHeader(.themeSurface)
            } footer: {
                Text(.themeDynamicHint)
            }
            Section {
                NavigationLink {
                    SocialsForm(store: store)
                } label: {
                    Text(store.xHandle == nil && store.instagramHandle == nil ? .profileAddSocials : .profileEditSocials).chevron()
                }
                NavigationLink { AppIconView() } label: {
                    HStack(spacing: Space.item) {
                        Text(.settingsAppIcon).frame(maxWidth: .infinity, alignment: .leading)
                        AppIconImage(slam: .chosenIcon, size: 34)
                    }
                    .chevron()
                }
                Button { openURL(URL(string: UIApplication.openSettingsURLString)!) } label: {
                    RowLabel(title: String(localized: .langLabel), value: language)
                }
                .accessibilityHint(Text(.settingsLanguageHint))
                if !blocked.names.isEmpty {
                    NavigationLink { BlockedView() } label: { RowLabel(title: String(localized: .settingsBlocked), value: "\(blocked.names.count)").chevron() }
                }
            }
            if reminders.open {
                Section {
                    if reminders.hasChoices {
                        toggle(.notificationsJoin, .join)
                        toggle(.notificationsPicks, .picks)
                        toggle(.notificationsResults, .results)
                    } else {
                        toggle(.reminderTitle, .picks)
                    }
                    if reminders.permission == .denied {
                        Button { openURL(URL(string: UIApplication.openNotificationSettingsURLString)!) } label: { Text(.reminderDenied).chevron() }
                    }
                } header: {
                    if reminders.hasChoices { CourtHeader(.notificationsTitle) }
                } footer: {
                    Text(reminders.hasChoices ? .notificationsHint : .reminderHint)
                }
            }
            Section {
                NavigationLink(value: SeasonPage.rules) { Text(.gameTitle).chevron() }
                NavigationLink { PrivacyView() } label: { Text(.loginPrivacyTitle).chevron() }
                Button { draft = MailDraft(isContact: true) } label: { RowLabel(title: String(localized: .sponsorContactTitle), subtitle: Contact.email) }
            }
            if let deleteError { Section { Text(deleteError).foregroundStyle(.danger) } }
            Section {
                if let email = supabase.auth.currentUser?.email { RowLabel(title: String(localized: .loginEmail), subtitle: email) }
                SignOutButton()
                Button(role: .destructive) { confirmDelete = true } label: {
                    Text(.profileDeleteAccount).foregroundStyle(.danger)
                        .opacity(deleting ? 0 : 1)
                        .overlay { if deleting { ProgressView().tint(.white) } }
                }
                .disabled(deleting)
                .growsInto("delete", zoom)
            }
            Section {
                VStack(spacing: Space.item) {
                    Wordmark().foregroundStyle(StadiumLook.cream).frame(width: 130)
                    Text(verbatim: "\(String(localized: .settingsVersion)) \(version)").font(.footnote).foregroundStyle(.quiet)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 8)
                .onCourtRow()
            }
        }
        .pageTitle(.settingsTitle)
        .mailDraft($draft)
        .sheet(isPresented: $confirmDelete) {
            ConfirmSheet(
                title: String(localized: .profileDeleteTitle), message: String(localized: .profileDeleteText(name: String(localized: .commonDeletedUser))),
                confirm: .profileDelete, destructive: true
            ) { Task { await deleteAccount() } }
            .grows(from: "delete", zoom)
        }
        .trackScreen("settings")
    }

    private func toggle(_ title: LocalizedStringResource, _ choice: Reminders.Choice) -> some View {
        Toggle(title, isOn: Binding { reminders.isOn(choice) } set: { on in Task { await reminders.turn(choice, on: on) } })
            .tint(.ball)
            .disabled(reminders.permission == .denied)
    }

    /// The courts to choose from, each one painted: the whole app changes under the finger.
    private var surfaces: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: Space.item) {
                SurfaceTile(name: .themeDynamic, court: themes.dynamic, chosen: themes.slam == nil) { choose(nil) }
                ForEach(ThemeStore.slams, id: \.id) { slam, _ in
                    SurfaceTile(name: slam.slamName, court: slam, chosen: themes.slam == slam) { choose(slam) }
                }
            }
            .padding(.horizontal, Space.card)
            .padding(.vertical, 7) // the ring of the chosen one
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -Space.card) // out to the edges of the screen
        .sensoryFeedback(.selection, trigger: themes.slam)
    }

    private func choose(_ slam: Theme.ID?) { withAnimation(.arrive) { themes.slam = slam } }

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

/// A court to wear, as a small print of it.
private struct SurfaceTile: View {
    let name: LocalizedStringResource
    let court: Theme.ID
    let chosen: Bool
    let action: () -> Void
    @ScaledMetric(relativeTo: .caption) private var width = 84

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                CourtPrint()
                    .frame(width: width, height: width)
                    .environment(\.theme, Theme[court])
                    .chosenTile(chosen, corner: 20)
                Text(name).font(.caption.weight(chosen ? .bold : .medium)).multilineTextAlignment(.center)
            }
            .frame(width: width)
        }
        .buttonStyle(.pressable)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

private extension View {
    /// A picture to choose, cut to a tile; the chosen one has a white line around it.
    func chosenTile(_ chosen: Bool, corner: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: corner, style: .continuous)
        return clipShape(shape).glassEdge(shape)
            .overlay { shape.inset(by: -4).stroke(.white, lineWidth: 3).opacity(chosen ? 1 : 0) }
            .animation(.move, value: chosen)
    }
}

struct AppIconImage: View {
    let slam: Theme.ID
    let size: CGFloat

    var body: some View {
        Image("AppIconPreview-\(slam.rawValue)").resizable().frame(width: size, height: size)
            .clipShape(.rect(cornerRadius: size * 0.225, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// The four icons of the app, one per Slam. iOS keeps the choice, and tells the player itself that the icon has changed.
private struct AppIconView: View {
    @State private var current = Theme.ID.chosenIcon
    @State private var failed = false

    var body: some View {
        CourtList {
            Section {
                LazyVGrid(columns: [GridItem(spacing: Space.card), GridItem()], spacing: Space.card) {
                    ForEach(ThemeStore.slams.map(\.id), id: \.self) { slam in
                        let chosen = current == slam
                        Button { Task { await choose(slam) } } label: {
                            VStack(spacing: 14) {
                                AppIconImage(slam: slam, size: 96).chosenTile(chosen, corner: 96 * 0.225)
                                Text(slam.slamName).font(.subheadline.weight(chosen ? .bold : .medium)).multilineTextAlignment(.center)
                            }
                            .padding(.vertical, 20)
                            .padding(.horizontal, 8)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                            .pane()
                            .contentShape(.card)
                        }
                        .buttonStyle(.pressable)
                        .accessibilityAddTraits(chosen ? .isSelected : [])
                    }
                }
                .onCourtRow()
            }
            if failed { Section { Text(.settingsAppIconError).foregroundStyle(.danger) } }
        }
        .sensoryFeedback(.selection, trigger: current)
        .pageTitle(.settingsAppIcon)
        .trackScreen("app_icon")
    }

    private func choose(_ slam: Theme.ID) async {
        guard current != slam else { return }
        failed = false
        do {
            try await UIApplication.shared.setAlternateIconName(slam.iconName)
            Analytics.track(.appIconChanged(court: slam))
        } catch {
            failed = true
        }
        current = .chosenIcon
    }
}

extension Theme.ID {
    /// The Australian Open is the app's main icon, which has no name for iOS.
    fileprivate var iconName: String? { self == .ao ? nil : "AppIcon-\(rawValue)" }
    /// The icon on the home screen: the main one too when iOS gives a name that the app no longer has.
    static var chosenIcon: Theme.ID { ThemeStore.slams.first { $0.id.iconName == UIApplication.shared.alternateIconName }?.id ?? .ao }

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
                Text(.profileSocialsHint)
            }
            if let error { Section { Text(error).foregroundStyle(.danger) } }
            Section {
                PrimaryButton(title: .profileSave, busy: saving, action: save)
                    .onCourtRow()
            }
        }
        .sensoryFeedback(.error, trigger: error) { $1 != nil }
        .pageTitle(store.xHandle == nil && store.instagramHandle == nil ? .profileAddSocials : .profileEditSocials)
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

/// The players hidden on this phone.
private struct BlockedView: View {
    @Environment(BlockedPlayers.self) private var blocked
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        CourtList {
            Section {
                ForEach(blocked.names.sorted { $0.value < $1.value }, id: \.key) { id, name in
                    AdaptiveStack(spacing: Space.item) {
                        Text(name).font(.headline).frame(maxWidth: .infinity, alignment: .leading)
                        Button(.settingsUnblock) { blocked.unblock(id) }.buttonStyle(.plain).fontWeight(.semibold).frame(minHeight: 44)
                    }
                }
            } footer: {
                Text(.settingsBlockedHint)
            }
        }
        .onChange(of: blocked.names.isEmpty) { dismiss() }
        .pageTitle(.settingsBlocked)
        .trackScreen("blocked")
    }
}

/// What the website says on the sign-up page about the data it keeps.
private struct PrivacyView: View {
    var body: some View {
        CourtList {
            Section { Text(.loginPrivacyBody) }
        }
        .pageTitle(.loginPrivacyTitle)
        .trackScreen("privacy")
    }
}

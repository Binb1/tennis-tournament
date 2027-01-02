import SwiftUI

/// What a sheet of the Leagues tab asks for.
enum LeagueForm: Identifiable {
    case create
    /// `code`: from an invitation link (src/pages/JoinLeague.tsx); empty to type it in.
    case join(code: String = "")
    case rename(League)

    var id: String {
        switch self {
        case .create: "create"
        case .join(let code): "join-\(code)"
        case .rename(let league): "rename-\(league.id)"
        }
    }
}

/// One text field and one button: create a league, join with a code, rename. Closes once the database accepted it.
struct LeagueFormView: View {
    let form: LeagueForm
    let store: SeasonStore
    /// Called once it went through, with the league's id when the call returns it (create, join).
    var onDone: (UUID?) -> Void = { _ in }
    @State private var text = ""
    @State private var busy = false
    @State private var error: String?
    /// The league of the invitation link, once read.
    @State private var invite: LeagueInvite?
    /// The link's code is no longer a league's.
    @State private var badLink = false
    @FocusState private var typing: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        CourtStack(inSheet: true) {
            CourtList {
                if linked, let invite {
                    let members = String(localized: .leaguesMembers(count: invite.members))
                    Section {
                        RowLabel(title: invite.name, subtitle: "\(String(localized: .leaguesInvitedBy(owner: invite.owner))) · \(members)")
                        if invite.is_member { Text(.leaguesAlreadyIn) }
                    }
                }
                if linked, badLink { Section { Text(.leaguesBadCode) } }
                field
                if let error { Section { Text(error).foregroundStyle(.danger) } }
                Section {
                    // It lights up once there is something to send.
                    PrimaryButton(title: button, busy: busy, style: valid ? .primary : .secondary, action: submit).disabled(!valid)
                        .animation(.arrive, value: valid)
                        .onCourtRow()
                }
                // Without a league, the page under it has said so.
                if case .create = form, store.leagues?.isEmpty == false { Section { Text(.leaguesIntro(max: String(League.maximum))).courtNote() } }
            }
            .sensoryFeedback(.error, trigger: error) { $1 != nil }
            .pageTitle(title)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(.leaguesCancel) { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
        .interactiveDismissDisabled(busy)
        .task {
            typing = !linked
            switch form {
            case .create: break
            case .rename(let league): text = league.name
            case .join(let code):
                text = code
                guard !code.isEmpty else { return }
                // Only says whose league it is: joining works without it.
                do {
                    invite = try await LeagueInvite.load(code: code)
                    badLink = invite == nil
                } catch {}
            }
        }
    }

    /// The code is the invitation link's, not one typed in.
    private var linked: Bool {
        if case .join(let code) = form { !code.isEmpty && text == code } else { false }
    }
    private var isMember: Bool { linked && invite?.is_member == true }

    @ViewBuilder private var field: some View {
        if case .join = form {
            Section {
                TextField(text: $text, prompt: Text(verbatim: "")) { Text(label) }
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .focused($typing)
                    .foregroundStyle(.clear) // the cells show it
                    .tint(.clear)
                    .frame(maxWidth: .infinity, minHeight: 60)
                    .background { CodeCells(code: text, typing: typing) }
                    .contentShape(.rect)
                    .onTapGesture { typing = true }
                    .onChange(of: text) { text = String(text.uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }.prefix(6)) }
                    .onCourtRow()
            } footer: {
                Text(.leaguesCodeHint)
            }
        } else {
            Section {
                FormField(label) {
                    TextField(text: $text, prompt: Text(.leaguesNamePlaceholder).foregroundStyle(.hint)) { Text(label) }
                        .font(.title3.weight(.semibold))
                        .textInputAutocapitalization(.sentences)
                        .focused($typing)
                        .onChange(of: text) { text = String(text.prefix(40)) }
                }
            }
        }
    }

    private var valid: Bool {
        if case .join = form { return text.count == 6 && !(linked && badLink) }
        return text.trimmingCharacters(in: .whitespaces).count >= 2
    }

    private var title: LocalizedStringResource {
        switch form {
        case .create: .leaguesCreateTitle
        case .join: .leaguesJoinTitle
        case .rename: .leaguesRename
        }
    }

    private var label: LocalizedStringResource {
        if case .join = form { .leaguesCodeLabel } else { .leaguesNameLabel }
    }

    private var button: LocalizedStringResource {
        switch form {
        case .create: busy ? .leaguesCreating : .leaguesCreate
        case .join: isMember ? .leaguesOpen : busy ? .leaguesJoining : .leaguesJoin
        case .rename: .leaguesSave
        }
    }

    private func submit() {
        let action: LeagueAction = switch form {
        case .create: .create(name: text)
        case .join: .join(code: text, via: linked ? "link" : "code")
        case .rename(let league): .rename(league, name: text)
        }
        busy = true
        error = nil
        Task {
            do {
                var id = invite?.id
                if !isMember {
                    id = try await action.run()
                    if let event = action.event { Analytics.track(event) }
                }
                await store.loadLeagues(refresh: true)
                dismiss()
                onDone(id)
            } catch {
                self.error = leagueError(error)
            }
            busy = false
        }
    }
}

/// The six characters of an invite code, one pane each; the next one to type is lit.
private struct CodeCells: View {
    let code: String
    let typing: Bool

    var body: some View {
        let letters = Array(code), shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        HStack(spacing: 8) {
            ForEach(0..<6, id: \.self) { i in
                Text(verbatim: i < letters.count ? String(letters[i]) : " ")
                    .font(.display(40))
                    .minimumScaleFactor(0.5)
                    .contentTransition(.opacity)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .pane(shape)
                    .overlay { if typing, i == min(letters.count, 5) { shape.strokeBorder(.ball, lineWidth: 2) } }
            }
        }
        .animation(.press, value: code)
        .accessibilityHidden(true)
    }
}

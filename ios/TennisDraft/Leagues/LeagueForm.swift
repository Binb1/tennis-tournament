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
        CourtStack(layer: .sheet) {
            CourtList {
                if linked, let invite {
                    let members = String(localized: .leaguesMembers(count: invite.members))
                    Section {
                        RowLabel(title: invite.name, subtitle: "\(String(localized: .leaguesInvitedBy(owner: invite.owner))) · \(members)")
                        if invite.is_member { Text(.leaguesAlreadyIn) }
                    }
                }
                if linked, badLink { Section { Text(.leaguesBadCode) } }
                Section {
                    VStack(alignment: .leading, spacing: Space.line) {
                        Text(label).font(.subheadline).foregroundStyle(.quiet)
                        field.focused($typing)
                        if case .join = form { Text(.leaguesCodeHint).font(.subheadline).foregroundStyle(.quiet) }
                    }
                    .wholeHeight()
                }
                if let error { Section { Text(error).foregroundStyle(.danger) } }
                Section {
                    PrimaryButton(title: button, busy: busy, action: submit).disabled(!valid)
                        .onCourtRow()
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(.leaguesCancel) { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
        .interactiveDismissDisabled(busy)
        .preferredColorScheme(.dark)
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
            TextField(text: $text, prompt: Text(verbatim: "ABC234").foregroundStyle(.white.opacity(0.75))) { Text(label) }
                .font(.system(.title2, design: .monospaced).bold())
                .textInputAutocapitalization(.characters)
                .onChange(of: text) { text = String(text.uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }.prefix(6)) }
        } else {
            TextField(text: $text, prompt: Text(.leaguesNamePlaceholder).foregroundStyle(.quiet)) { Text(label) }
                .font(.title3)
                .textInputAutocapitalization(.sentences)
                .onChange(of: text) { text = String(text.prefix(40)) }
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

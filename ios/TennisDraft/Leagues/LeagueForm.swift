import SwiftUI

/// What a sheet of the Leagues tab asks for.
enum LeagueForm: Identifiable {
    case create, join
    case rename(League)

    var id: String {
        switch self {
        case .create: "create"
        case .join: "join"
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
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        CourtStack(isSheet: true) {
            CourtList {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(label).font(.subheadline).foregroundStyle(.quiet)
                        field
                        if case .join = form { Text(.leaguesCodeHint).font(.subheadline).foregroundStyle(.quiet) }
                    }
                    .rowPadding()
                }
                if let error { Section { Text(error).foregroundStyle(.danger) } }
                Section {
                    PrimaryButton(title: button, busy: busy, action: submit).disabled(!valid)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(.leaguesCancel) { dismiss() } } }
        }
        .interactiveDismissDisabled(busy)
        .preferredColorScheme(.dark)
        .onAppear { if case .rename(let league) = form { text = league.name } }
    }

    @ViewBuilder private var field: some View {
        if case .join = form {
            TextField(text: $text, prompt: Text(verbatim: "ABC234")) { Text(label) }
                .font(.system(.title2, design: .monospaced).bold())
                .textInputAutocapitalization(.characters)
                .onChange(of: text) { text = String(text.uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }.prefix(6)) }
        } else {
            TextField(text: $text, prompt: Text(.leaguesNamePlaceholder)) { Text(label) }
                .font(.title3)
                .textInputAutocapitalization(.sentences)
                .onChange(of: text) { text = String(text.prefix(40)) }
        }
    }

    private var valid: Bool {
        if case .join = form { return text.count == 6 }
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
        case .join: busy ? .leaguesJoining : .leaguesJoin
        case .rename: .leaguesSave
        }
    }

    private func submit() {
        let action: LeagueAction = switch form {
        case .create: .create(name: text)
        case .join: .join(code: text)
        case .rename(let league): .rename(league, name: text)
        }
        busy = true
        error = nil
        Task {
            do {
                let id = try await action.run()
                if let event = action.event { Analytics.track(event) }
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

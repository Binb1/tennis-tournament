import SwiftUI

/// The sheets of a tournament's page.
enum TournamentSheet: Identifiable, Hashable {
    case round(Round), fill, champion
    var id: Self { self }
}

/// Picks the player of one round. Closes once the pick is saved, or when the round locks.
struct PlayerPicker: View {
    let store: TournamentStore
    let round: Round
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SheetStack(store: store) {
            PlayerList(store: store, round: round) { _ in dismiss() } header: { EmptyView() }
        }
        .onChange(of: store.openRounds.contains(round)) { _, open in if !open { dismiss() } }
    }
}

/// Fills the open rounds one after the other. Each pick is saved as it is made, so closing keeps them all.
struct FillRounds: View {
    let store: TournamentStore
    @State private var roundID: UUID?
    @State private var showBracket = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let rounds = store.openRounds
        // The chosen round; at first, and when it locks, the first one without a pick.
        let step = rounds.firstIndex { $0.id == roundID } ?? rounds.firstIndex(where: isEmpty) ?? 0
        SheetStack(store: store) {
            if rounds.isEmpty {
                CourtList { Section { Text(.tournamentNoOpenRound) } }
            } else {
                PlayerList(store: store, round: rounds[step]) { wasEmpty in
                    if wasEmpty { next(after: step) }
                } header: {
                    let filled = rounds.count { !isEmpty($0) }
                    ProgressView(value: Double(filled), total: Double(rounds.count)) {
                        Text(.tournamentFilled(count: filled, total: String(rounds.count))).font(.headline)
                    }
                    .padding(.vertical, 4)
                }
                .id(rounds[step].id)
                // A bar of its own under the list: no row slides beneath the buttons.
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    // Short at any text size, so it never takes the room of the rows.
                    HStack(spacing: 12) {
                        Button { roundID = rounds[step - 1].id } label: { Text(.pickPrevious).frame(maxWidth: .infinity, minHeight: 36) }
                            .buttonStyle(.glass)
                            .controlSize(.large)
                            .disabled(step == 0)
                        if step < rounds.count - 1 {
                            Button(.pickNext) { roundID = rounds[step + 1].id }.buttonStyle(.primary)
                        } else {
                            Button(.tournamentFinish) { dismiss() }.buttonStyle(.primary)
                        }
                    }
                    .lineLimit(1)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .padding(.horizontal)
                    .padding(.vertical, 12)
                    .background(.bar)
                }
                .onAppear { roundID = rounds[step].id }
                .toolbar { Button(.tournamentViewBracket) { showBracket = true } }
                .fullScreenCover(isPresented: $showBracket) { BracketView(store: store, pick: rounds[step]) }
            }
        }
    }

    private func isEmpty(_ round: Round) -> Bool { store.detail?.pick(in: round) == nil }

    /// On to the next round without a pick, back to an earlier one if a pick left it empty. All filled: done.
    private func next(after step: Int) {
        let rounds = store.openRounds
        guard let round = rounds.dropFirst(step + 1).first(where: isEmpty) ?? rounds.first(where: isEmpty) else { return dismiss() }
        roundID = round.id
    }
}

/// Predicts the champion. Closes once the prediction is saved, or when round 1 locks.
struct ChampionPicker: View {
    let store: TournamentStore
    @State private var query = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SheetStack(store: store) {
            CourtList {
                PlayerSearch(query: $query)
                if let detail = store.detail {
                    if query.isEmpty {
                        Section { Text(.tournamentChampionEditable).font(.subheadline).foregroundStyle(.quiet) }
                    }
                    if let champion = detail.champion, champion.matches(query) {
                        CurrentPick(store: store, player: champion, savingID: detail.tournament.id, remove: .tournamentRemovePick) {
                            await store.predict(nil)
                        }
                    }
                    let players = detail.championChoices.filter { $0 != detail.champion && $0.matches(query) }
                    Section {
                        ForEach(players) { player in
                            PlayerButton(store: store, player: player) {
                                Task { if await store.predict(player) { dismiss() } }
                            }
                        }
                        if players.isEmpty, detail.champion?.matches(query) != true { Text(.tournamentNoPlayer) }
                    }
                }
            }
            .navigationTitle(.tournamentChampion)
        }
        .onChange(of: store.detail?.championOpen(now: store.now)) { _, open in if open == false { dismiss() } }
    }
}

/// The players for one round: my pick, those I can pick, and the others, folded, each with the reason.
private struct PlayerList<Header: View>: View {
    let store: TournamentStore
    let round: Round
    /// The pick is saved; says whether the round had none before.
    let onPicked: (Bool) -> Void
    @ViewBuilder let header: Header
    @State private var query = ""
    @State private var showBlocked = false
    @State private var toConfirm: TournamentDetail.Choice?

    var body: some View {
        CourtList {
            PlayerSearch(query: $query)
            if let detail = store.detail {
                let mine = detail.pick(in: round)
                let choices = detail.choices(for: round, now: store.now).filter { $0.player != mine && $0.player.matches(query) }
                let open = choices.filter { $0.block == nil }, blocked = choices.filter { $0.block != nil }
                if query.isEmpty {
                    Section {
                        header
                        LockRow(round: round, points: detail.points(for: round), planned: round != store.openRounds.first)
                    }
                }
                if let mine, mine.matches(query) {
                    CurrentPick(
                        store: store, player: mine, line: detail.matchLine(mine, in: round),
                        warning: detail.draw.lostRound[mine.id] == nil ? nil : String(localized: .tournamentPlayerOutChange),
                        savingID: round.id, remove: .tournamentRemovePick
                    ) { await store.clear(round) }
                }
                Section {
                    ForEach(open) { choice in
                        PlayerButton(
                            store: store, player: choice.player, line: detail.matchLine(choice.player, in: round),
                            effects: choice.effects
                        ) {
                            if choice.effects.isEmpty { pick(choice.player) } else { toConfirm = choice }
                        }
                    }
                    if choices.isEmpty, mine?.matches(query) != true { Text(.tournamentNoPlayer) }
                }
                if !blocked.isEmpty {
                    Section {
                        // A search looks through everyone.
                        DisclosureGroup(isExpanded: Binding(get: { showBlocked || !query.isEmpty }, set: { showBlocked = $0 })) {
                            ForEach(blocked) { choice in
                                RowLabel(title: choice.player.title, subtitle: choice.block?.reason).foregroundStyle(.quiet)
                            }
                        } label: {
                            Text(.tournamentShowUnavailable(count: blocked.count))
                        }
                    }
                }
                Section {
                    Text(round.idx == 1 ? .tournamentLockFirst : .tournamentLockRound).font(.subheadline).foregroundStyle(.quiet)
                }
            }
        }
        .navigationTitle(roundName(round.name))
        .sheet(item: $toConfirm) { choice in
            ConfirmPick(choice: choice) { pick(choice.player) }
        }
    }

    private func pick(_ player: Player) {
        let wasEmpty = store.detail?.pick(in: round) == nil
        Task { if await store.pick(player, in: round) { onPicked(wasEmpty) } }
    }
}

/// What picking a player changes, before it happens. A sheet and not an alert: an alert's message cannot be given a readable colour.
private struct ConfirmPick: View {
    let choice: TournamentDetail.Choice
    let confirm: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        CourtStack(isSheet: true) {
            CourtList {
                Section {
                    Text(choice.effects.map(\.explanation).joined(separator: "\n\n"))
                }
                Section {
                    PrimaryButton(title: .pickConfirm) { dismiss(); confirm() }
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                    Button(role: .cancel) { dismiss() } label: {
                        Text(.profileCancel).frame(maxWidth: .infinity)
                    }
                }
            }
            .navigationTitle(choice.player.name)
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium, .large])
    }
}

/// My current choice, and the way to remove it.
private struct CurrentPick: View {
    let store: TournamentStore
    let player: Player
    var line: String?
    var warning: String?
    let savingID: UUID
    let remove: LocalizedStringResource
    let onRemove: () async -> Bool

    var body: some View {
        Section {
            PlayerLabel(player: player, subtitle: line, warnings: warning.map { [$0] } ?? [])
            Button(role: .destructive) { Task { await onRemove() } } label: {
                HStack {
                    Text(remove).foregroundStyle(.danger)
                    Spacer()
                    if store.saving == savingID { ProgressView() }
                }
            }
            .disabled(store.saving != nil)
        } header: {
            CourtHeader(.tournamentMyPick)
        }
    }
}

/// A player to tap. Shows a spinner while he is being saved; nobody else can be tapped meanwhile.
private struct PlayerButton: View {
    let store: TournamentStore
    let player: Player
    var line: String?
    var effects: [TournamentDetail.Effect] = []
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                PlayerLabel(
                    player: player, subtitle: line, notes: effects.filter { !$0.isLoss }.map(\.short),
                    warnings: effects.filter(\.isLoss).map(\.short)
                )
                if store.saving == player.id { ProgressView() }
            }
        }
        .disabled(store.saving != nil)
    }
}

/// A sheet on the court, with a close button. It stays open while something is being saved.
private struct SheetStack<Content: View>: View {
    let store: TournamentStore
    @ViewBuilder let content: Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        CourtStack(isSheet: true) {
            content
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button(role: .close) { dismiss() } }
                }
        }
        .interactiveDismissDisabled(store.saving != nil)
        .preferredColorScheme(.dark) // the sheet's alerts are dark glass too
        .saveFailure(store)
    }
}

extension View {
    /// Says why a change was not saved, with a retry when it can help. `active` is false under a sheet, which shows it itself.
    func saveFailure(_ store: TournamentStore, active: Bool = true) -> some View {
        alertOffCourt { view in
            view.alert(
                Text(store.failure?.title ?? .pickNotSaved),
                isPresented: Binding(get: { active && store.failure != nil }, set: { if !$0 { store.failure = nil } }),
                presenting: store.failure
            ) { failure in
                if let retry = failure.retry { Button(.shellRetry) { Task { _ = await retry() } } }
                Button(.tournamentClose, role: .cancel) {}
            } message: { failure in
                Text(failure.reason)
            }
        }
    }
}

/// The search field, as the first row of the list. The system's search bar is a lighter glass than the court, with a placeholder too faint to read.
private struct PlayerSearch: View {
    @Binding var query: String

    var body: some View {
        Section {
            TextField(text: $query, prompt: Text(.tournamentSearchPlayer).foregroundStyle(.quiet)) { Text(.tournamentSearchPlayer) }
                .autocorrectionDisabled()
                .submitLabel(.search)
        }
    }
}

private extension Player {
    func matches(_ query: String) -> Bool { query.trimmedOrNil.map(name.localizedStandardContains) ?? true }
}

private extension TournamentDetail.Block {
    var reason: String {
        switch self {
        case .withdrawn: String(localized: .tournamentWithdrawn)
        case .out(let round): String(localized: .tournamentOutAt(round: roundName(round.name)))
        case .bye(let round): String(localized: .tournamentByeAt(round: roundName(round.name)))
        case .used(let round): String(localized: .tournamentUsedAt(round: roundName(round.name)))
        case .meets(let pick): pick.meetsShort
        }
    }
}

private extension TournamentDetail.Effect {
    /// Keeping both picks is a sure loss.
    var isLoss: Bool { if case .meets = self { true } else { false } }

    /// On the player's row.
    var short: String {
        switch self {
        case .moves(let round): String(localized: .tournamentMovesHere(round: roundName(round.name)))
        case .removes(let pick): String(localized: .tournamentRemovesPick(player: pick.player.shortName, round: roundName(pick.round.name)))
        case .meets(let pick): pick.meetsShort
        }
    }

    /// Before confirming.
    var explanation: String {
        switch self {
        case .moves(let round): String(localized: .pickMoves(round: roundName(round.name)))
        case .removes(let pick): String(localized: .pickRemoves(round: roundName(pick.round.name), player: pick.player.name))
        case .meets(let pick): String(localized: .pickMeets(player: pick.player.name, round: roundName(pick.round.name)))
        }
    }
}

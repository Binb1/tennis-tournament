import SwiftUI

/// One league (src/pages/League.tsx): the code to share, its members ranked on the season, and what the owner can do.
struct LeagueView: View {
    let store: SeasonStore
    let id: UUID
    @State private var form: LeagueForm?
    @State private var confirm: Confirm?
    @State private var error: String?
    @Environment(\.dismiss) private var dismiss

    /// The actions that cannot be undone ask first.
    private enum Confirm: Identifiable {
        case newCode, leave
        case remove(League.Member)

        var id: String {
            switch self {
            case .newCode: "newCode"
            case .leave: "leave"
            case .remove(let member): "remove-\(member.id)"
            }
        }
    }

    var body: some View {
        CourtList {
            if let league = store.league(id) {
                content(league)
            } else if store.leaguesError == nil && store.leagues == nil {
                LoadingView()
            } else {
                Section { Text(.leaguesNotFound) }
            }
        }
        .navigationTitle(store.league(id)?.name ?? "")
        .toolbar {
            if let league = store.league(id), league.ownerID == store.userID {
                Button(.leaguesRename) { form = .rename(league) }
            }
        }
        .sheet(item: $form) { LeagueFormView(form: $0, store: store) }
        .alertOffCourt { view in
            view.alert(
                Text(confirm.map { title($0) } ?? .leaguesLeave),
                isPresented: Binding(get: { confirm != nil }, set: { if !$0 { confirm = nil } }),
                presenting: confirm
            ) { confirm in
                Button(button(confirm), role: .destructive) { Task { await run(confirm) } }
                Button(.leaguesCancel, role: .cancel) {}
            } message: { confirm in
                if case .leave = confirm, store.league(id)?.ownerID == store.userID { Text(.leaguesLeaveOwner) }
            }
        }
        .refreshable { await store.loadLeagues(refresh: true); await store.loadSeason(refresh: true) }
        .task { await store.loadLeagues(); await store.loadSeason() }
    }

    @ViewBuilder private func content(_ league: League) -> some View {
        let owner = league.ownerID == store.userID
        if let error { Section { Text(error).foregroundStyle(.danger) } }
        Section {
            VStack(alignment: .leading, spacing: 12) {
                Text(.leaguesInviteBody).foregroundStyle(.quiet)
                Text(verbatim: league.code)
                    .font(.system(.largeTitle, design: .monospaced).bold())
                    .tracking(4)
                    .textSelection(.enabled)
                ShareLink(item: league.inviteURL, subject: Text(league.name), message: Text(.leaguesShareText(name: league.name))) {
                    Text(.leaguesShare)
                }
                .buttonStyle(.primary)
            }
            .rowPadding()
            if owner { Button(.leaguesNewCode) { confirm = .newCode } }
        } header: {
            CourtHeader(.leaguesInviteTitle)
        }
        standings(league, owner: owner)
        Section {
            Button(role: .destructive) { confirm = .leave } label: { Text(.leaguesLeave).foregroundStyle(.danger) }
        }
    }

    /// Members by rank on the newest season; those without points yet go last, by name.
    @ViewBuilder private func standings(_ league: League, owner: Bool) -> some View {
        if let data = store.season {
            let season = data.current
            let preSeason = data.isPreSeason(season)
            let ranks = Dictionary(uniqueKeysWithValues: data.ranking(of: season, among: league.memberIDs).map { ($0.id, $0) })
            let members = league.members.sorted { a, b in
                let (x, y) = (preSeason ? nil : ranks[a.id]?.rank, preSeason ? nil : ranks[b.id]?.rank)
                return x != y ? (x ?? .max) < (y ?? .max) : a.name.localizedCompare(b.name) == .orderedAscending
            }
            Section {
                ForEach(members) { member in
                    let mine = member.id == store.userID
                    StandingRow(
                        rank: preSeason ? "–" : ranks[member.id].map { String($0.rank) } ?? "–", name: member.name,
                        detail: member.id == league.ownerID ? String(localized: .leaguesOwner) : nil,
                        points: ranks[member.id]?.row.points ?? 0, mine: mine
                    )
                    .standingBackground(mine: mine)
                    .swipeActions {
                        if owner && !mine {
                            Button(role: .destructive) { confirm = .remove(member) } label: { Text(.leaguesRemove(name: member.name)) }
                        }
                    }
                }
            } header: {
                CourtHeader(.leaguesStandingsTitle(year: String(season)))
            }
        } else if let error = store.seasonError {
            ErrorRow(message: error) { await store.loadSeason(refresh: true) }
        } else {
            LoadingView()
        }
    }

    private func title(_ confirm: Confirm) -> LocalizedStringResource {
        switch confirm {
        case .newCode: .leaguesNewCode
        case .leave: .leaguesLeave
        case .remove: .leaguesRemoveConfirm
        }
    }

    private func button(_ confirm: Confirm) -> LocalizedStringResource {
        switch confirm {
        case .newCode: .leaguesNewCodeConfirm
        case .leave: .leaguesLeaveConfirm
        case .remove(let member): .leaguesRemove(name: member.name)
        }
    }

    private func run(_ confirm: Confirm) async {
        guard let league = store.league(id) else { return }
        let action: LeagueAction = switch confirm {
        case .newCode: .newCode(league)
        case .leave: .leave(league)
        case .remove(let member): .remove(league, userID: member.id)
        }
        do {
            try await action.run()
            error = nil
            await store.loadLeagues(refresh: true)
            if case .leave = confirm { dismiss() }
        } catch {
            self.error = leagueError(error)
        }
    }
}

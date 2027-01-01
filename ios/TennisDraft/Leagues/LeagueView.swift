import SwiftUI

/// One league (src/pages/League.tsx): the code to share, its members ranked on the season, and what the owner can do.
struct LeagueView: View {
    let store: SeasonStore
    let id: UUID
    @State private var form: LeagueForm?
    @State private var confirm: Confirm?
    @State private var error: String?
    @Namespace private var zoom
    @Environment(BlockedPlayers.self) private var blocked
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
        CourtPage {
            if let league = store.league(id) { PageHeader(title: league.name) { Text(league.subtitle(for: store.userID)).font(.subheadline).foregroundStyle(.quiet) } } else { PageHeader(title: String(localized: .shellNavLeagues)) }
        } content: {
            if let league = store.league(id) {
                OfflineNote(since: store.leagueOffline)
                content(league)
            } else if store.leaguesError == nil && store.leagues == nil {
                LoadingView()
            } else {
                Section { Text(.leaguesNotFound) }
            }
        }
        .sensoryFeedback(.error, trigger: error) { $1 != nil }
        .barTitle(store.league(id)?.name ?? "")
        .toolbar {
            if let league = store.league(id), league.ownerID == store.userID {
                ToolbarItem(placement: .topBarTrailing) { Button(.leaguesRename) { form = .rename(league) } }.matchedTransitionSource(id: LeagueForm.rename(league).id, in: zoom)
            }
        }
        .sheet(item: $form) { LeagueFormView(form: $0, store: store).grows(from: $0.id, zoom) }
        .sheet(item: $confirm) { confirm in
            ConfirmSheet(title: title(confirm), message: message(confirm), confirm: button(confirm), destructive: true) {
                Task { await run(confirm) }
            }
            .grows(from: confirm.id, zoom)
        }
        .refreshable { await store.refresh() }
        .task { await store.loadLeagues() }
        .task { await store.loadSeason() }
    }

    @ViewBuilder private func content(_ league: League) -> some View {
        let owner = league.ownerID == store.userID
        if let error { Section { Text(error).foregroundStyle(.danger) } }
        standings(league, owner: owner)
        Section {
            VStack(spacing: Space.card) {
                QRCode(text: league.inviteURL.absoluteString)
                    .frame(width: 180, height: 180)
                    .accessibilityLabel(Text(.leaguesQrLabel(name: league.name)))
                Text(verbatim: league.code)
                    .font(.display(40))
                    .tracking(4)
                    .textSelection(.enabled)
                ShareLink(item: league.inviteURL, subject: Text(league.name), message: Text(.leaguesShareText(name: league.name))) {
                    Text(.leaguesShare)
                }
                .buttonStyle(.primary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
        } header: {
            CourtHeader(.leaguesInviteTitle)
        } footer: {
            Text(.leaguesInviteBody)
        }
        Section {
            if owner { Button(.leaguesNewCode) { confirm = .newCode }.growsInto(Confirm.newCode.id, zoom) }
            Button(role: .destructive) { confirm = .leave } label: { Text(.leaguesLeave).foregroundStyle(.danger) }.growsInto(Confirm.leave.id, zoom)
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
            if !preSeason, let me = ranks[store.userID] { Section { MyFigures(me: me, count: ranks.count) } }
            Section {
                ForEach(members) { member in
                    let mine = member.id == store.userID
                    StandingRow(
                        rank: preSeason ? nil : ranks[member.id].map { String($0.rank) } ?? "–", id: member.id, name: member.name,
                        detail: member.id == league.ownerID ? String(localized: .leaguesOwner) : nil,
                        points: preSeason ? nil : ranks[member.id]?.row.points ?? 0, mine: mine, deleted: member.isDeleted, place: league.name,
                        remove: owner && !mine ? { confirm = .remove(member) } : nil
                    )
                    .myRow(mine)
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

    private func title(_ confirm: Confirm) -> String {
        switch confirm {
        case .newCode: String(localized: .leaguesNewCode)
        case .leave: String(localized: .leaguesLeave)
        case .remove: String(localized: .leaguesRemoveConfirm)
        }
    }

    private func message(_ confirm: Confirm) -> String? {
        if case .leave = confirm, store.league(id)?.ownerID == store.userID { return String(localized: .leaguesLeaveOwner) }
        return nil
    }

    private func button(_ confirm: Confirm) -> LocalizedStringResource {
        switch confirm {
        case .newCode: .leaguesNewCodeConfirm
        case .leave: .leaguesLeaveConfirm
        case .remove(let member): .leaguesRemove(name: blocked.name(of: member.id, member.name))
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

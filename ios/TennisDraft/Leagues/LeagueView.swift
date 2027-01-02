import SwiftUI

/// One league (src/pages/League.tsx): its members ranked on the season, then the way to invite. The rest is in its menu.
struct LeagueView: View {
    let store: SeasonStore
    let id: UUID
    @State private var form: LeagueForm?
    @State private var confirm: Confirm?
    @State private var inviting = false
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
            if let league = store.league(id) {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        if league.ownerID == store.userID {
                            Button(.leaguesRename) { form = .rename(league) }
                            Button(.leaguesNewCode) { confirm = .newCode }
                        }
                        Button(.leaguesLeave, role: .destructive) { confirm = .leave }
                    } label: { Label(.playerMore, systemImage: "ellipsis") }
                }
                .matchedTransitionSource(id: "menu", in: zoom)
            }
        }
        .sheet(item: $form) { LeagueFormView(form: $0, store: store).grows(from: "menu", zoom) }
        .sheet(isPresented: $inviting) { if let league = store.league(id) { InviteView(league: league).grows(from: "invite", zoom) } }
        .sheet(item: $confirm) { confirm in
            ConfirmSheet(title: title(confirm), message: message(confirm), confirm: button(confirm), destructive: true) {
                Task { await run(confirm) }
            }
            .grows(from: "menu", zoom)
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
            // Alone in it, that is what there is to do.
            Button(.leaguesInviteTitle) { inviting = true }.buttonStyle(league.members.count > 1 ? .secondary : .primary).growsInto("invite", zoom).onCourtRow()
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

/// The ways into a league: its QR code to scan, its code to type, its link to send.
private struct InviteView: View {
    let league: League
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        CourtStack(inSheet: true) {
            CourtList {
                Section {
                    VStack(spacing: Space.card) {
                        QRCode(text: league.inviteURL.absoluteString)
                            .frame(width: 180, height: 180)
                            .accessibilityLabel(Text(.leaguesQrLabel(name: league.name)))
                        Text(verbatim: league.code)
                            .font(.display(40))
                            .tracking(4)
                            .textSelection(.enabled)
                        Text(.leaguesInviteBody).font(.subheadline).foregroundStyle(.quiet).multilineTextAlignment(.center)
                        ShareLink(item: league.inviteURL, subject: Text(league.name), message: Text(.leaguesShareText(name: league.name))) {
                            Text(.leaguesShare)
                        }
                        .buttonStyle(.primary)
                    }
                    .frame(maxWidth: .infinity)
                    .onCourtRow()
                }
            }
            .pageTitle(.leaguesInviteTitle)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(role: .close) { dismiss() } } }
        }
        .presentationDetents([.fraction(0.72), .large])
        .trackScreen("league_invite")
    }
}

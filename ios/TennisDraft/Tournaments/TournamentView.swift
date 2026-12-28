import Supabase
import SwiftUI

/// A tournament's page (TournamentView in src/pages/Tournament.tsx), painted in the tournament's own court.
struct TournamentView: View {
    let tournament: Tournament
    let userID: UUID
    @Environment(\.theme) private var playerTheme

    var body: some View {
        let theme = tournament.theme.flatMap(Theme.ID.init).map { Theme[$0] } ?? playerTheme
        TournamentPage(tournament: tournament, userID: userID)
            .environment(\.theme, theme)
            .tint(theme.color)
    }
}

private struct TournamentPage: View {
    enum Tab { case pick, board, draw }

    let userID: UUID
    @State private var tournament: Tournament
    @State private var detail: TournamentDetail?
    @State private var error: String?
    @State private var now = Date.now
    @State private var tab = Tab.pick
    @State private var joining = false
    @State private var joinError: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    init(tournament: Tournament, userID: UUID) {
        _tournament = State(initialValue: tournament)
        self.userID = userID
    }

    private var title: String { [tournament.flag, tournament.name].compactMap { $0 }.joined(separator: " ") }

    private func fact(_ text: String, _ symbol: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Image(systemName: symbol).imageScale(.small)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
        .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: false)
    }

    private var facts: some View {
        let items = Group {
            fact(tournament.statusLabel + " · " + tournament.tour, "flag.checkered")
            fact(formatDate(tournament.startsAt), "calendar")
            fact(String(localized: .tournamentEntries(count: tournament.entryCount)), "person.2")
        }
        return Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) { items }
            } else {
                Flow(spacing: 12) { items }
            }
        }
    }

    /// The next lock: when it passes the page reads the tournament again, so the current round flips by itself.
    private var nextLock: Date? { detail?.rounds.first { $0.locksAt > now }?.locksAt }

    var body: some View {
        List {
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.title.bold())
                    .accessibilityAddTraits(.isHeader)
                facts
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 4, trailing: 4))
            if let detail { recap(detail) }
            if let error {
                Section {
                    Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.red)
                    Button(.shellRetry) { Task { await reload() } }
                }
            }
            if let detail {
                if !tournament.test, !detail.rounds.isEmpty { StakeCard(detail: detail) }
                join(detail)
                Section {
                    Picker(selection: $tab) {
                        Text(.tournamentTabPick).tag(Tab.pick)
                        Text(.tournamentTabBoard).tag(Tab.board)
                        Text(.tournamentTabDraw).tag(Tab.draw)
                    } label: {
                        Text(.tournamentTabPick)
                    }
                    .segmentedOrMenu(typeSize)
                    .labelsHidden()
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)
                }
                switch tab {
                case .pick: MyPickView(detail: detail)
                case .board: LeaderboardView(detail: detail)
                case .draw: DrawView(detail: detail)
                }
            } else if error == nil {
                LoadingView().listRowBackground(Color.clear)
            }
        }
        .courtWash()
        .listSectionSpacing(.compact)
        .contentMargins(.top, 0, for: .scrollContent)
        .navigationTitle("") // the heading row is the title
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await reload() }
        .task { await reload() }
        .task(id: nextLock) {
            guard let nextLock else { return }
            try? await Task.sleep(until: .now + .seconds(max(0, nextLock.timeIntervalSinceNow) + 0.05), clock: .continuous)
            if Task.isCancelled { return }
            now = .now
            await reload()
        }
        .trackScreen("tournament")
    }

    /// My run in one small line above the page, once a round has locked.
    @ViewBuilder private func recap(_ detail: TournamentDetail) -> some View {
        let steps = detail.recap(now: now)
        if !steps.isEmpty {
            Section {
                Flow(spacing: 6) {
                    ForEach(steps) { RecapChip(step: $0) }
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(Text(.tournamentMyPath))
            }
        }
    }

    @ViewBuilder private func join(_ detail: TournamentDetail) -> some View {
        if tournament.canJoin(rounds: detail.rounds, now: now), detail.me == nil {
            Section {
                PrimaryButton(title: joining ? .tournamentJoining : .tournamentJoin, busy: joining) { Task { await join() } }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            } footer: {
                VStack(alignment: .leading, spacing: 8) {
                    if tournament.status == .live, let round = detail.rounds.first(where: { $0.locksAt > now }) {
                        Text(.tournamentLateJoin(round: roundName(round.name)))
                    }
                    if let joinError { Text(joinError).foregroundStyle(.red) }
                }
            }
        }
    }

    private func reload() async {
        do {
            let fresh = try await TournamentDetail.load(id: tournament.id, userID: userID)
            detail = fresh
            tournament = fresh.tournament
            error = nil
            now = .now
        } catch {
            if !wasCancelled(error) { self.error = error.localizedDescription }
        }
    }

    private func join() async {
        joining = true
        joinError = nil
        do {
            try await TournamentDetail.join(tournament.id)
            Analytics.track(.tournamentJoined(tournament))
            await reload()
        } catch {
            joinError = dbError((error as? PostgrestError)?.message ?? error.localizedDescription)
        }
        joining = false
    }
}

/// One round of my run: its short name and how it went.
private struct RecapChip: View {
    let step: TournamentDetail.Step

    var body: some View {
        HStack(spacing: 4) {
            Text(roundShort(step.round.name))
            if let symbol { Image(systemName: symbol).imageScale(.small) }
        }
        .fixedSize()
        .font(.caption.bold())
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .foregroundStyle(color)
        .background(color.opacity(0.15), in: .capsule)
        .overlay { if step.state == .missing || step.state == .waived { Capsule().strokeBorder(color, style: StrokeStyle(lineWidth: 1, dash: [3])) } }
        .strikethrough(step.state == .lost)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(roundName(step.round.name)) · \(spoken)"))
    }

    private var symbol: String? {
        switch step.state {
        case .won, .waived: "checkmark"
        case .lost: "xmark"
        case .pending: "circle.fill"
        case .missing: "minus"
        case .open: "pencil"
        case nil: nil
        }
    }

    private var color: Color {
        switch step.state {
        case .won: .green
        case .lost: .secondary
        case .pending, .waived, .open: .accentColor
        case .missing: .orange
        case nil: .secondary.opacity(0.5)
        }
    }

    private var spoken: String {
        let state: String? = switch step.state {
        case .won: String(localized: .tournamentChipWon)
        case .lost: String(localized: .tournamentChipLost)
        case .pending: String(localized: .tournamentChipPending)
        case .missing: String(localized: .tournamentChipMissing)
        case .waived: String(localized: .tournamentChipWaived)
        case .open: step.player == nil ? String(localized: .tournamentChipOpen) : nil
        case nil: nil
        }
        return [step.player, state].compactMap { $0 }.joined(separator: " · ")
    }
}

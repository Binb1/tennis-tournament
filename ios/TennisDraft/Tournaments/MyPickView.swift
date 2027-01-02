import SwiftUI

/// "My picks" tab: the round to pick for, then my run, then the champion prediction. Rows open a sheet of the page.
struct MyPickView: View {
    let store: TournamentStore
    let detail: TournamentDetail
    /// Goes up when a sheet closes on a change that was saved.
    let settled: Int
    @Binding var sheet: TournamentSheet?
    @Binding var pickInView: Bool
    let zoom: Namespace.ID

    var body: some View {
        if detail.me == nil {
            Section { Text(detail.tournament.status == .registration ? .tournamentJoinFirst : .tournamentNotJoined) }
            stake
        } else if detail.players.isEmpty {
            Section {
                Text(.tournamentDrawNotPublished)
                if let round = store.openRounds.first { LockLine(round: round, points: detail.points(for: round)) }
            }
            stake
        } else {
            standing
            if let latest, !store.openRounds.isEmpty { Section { resultRow(latest) } }
            if let round = store.openRounds.first {
                Section { PickCourt(store: store, detail: detail, round: round, settled: settled, sheet: $sheet, pickInView: $pickInView, zoom: zoom).onCourtRow() }
            }
            run
            championSection
            stake
        }
    }

    @ViewBuilder private var stake: some View {
        if !detail.tournament.test, !detail.rounds.isEmpty { StakeCard(detail: detail) }
    }

    // MARK: Where I stand

    @ViewBuilder private var standing: some View {
        if detail.won {
            Section { Statement(title: String(localized: .tournamentWinner), text: String(localized: .pickWonBody)) }
        } else if !detail.alive {
            let round = roundName(detail.eliminatedRound?.name ?? "")
            Section {
                Statement(title: String(localized: .tournamentEliminated), text: String(localized: .tournamentEliminatedAt(round: round)))
            }
        } else if store.openRounds.isEmpty {
            Section { Text(.tournamentNoOpenRound) }
        }
        let stale = detail.staleRounds(now: store.now)
        if !stale.isEmpty {
            Section {
                Text(.tournamentStale(rounds: stale.map { roundName($0.name) }.joined(separator: ", "))).foregroundStyle(.danger)
            }
        }
    }

    // MARK: My run

    @ViewBuilder private var run: some View {
        // The open round has its own card above: it does not come back as the first row of the run. The next ones without a player are
        // behind "Fill in every round", which goes through them.
        let steps = detail.run(now: store.now).filter {
            !($0.state == .open && ($0.round.id == store.openRounds.first?.id || $0.player == nil)) && !($0.round.id == latest?.round.id && !store.openRounds.isEmpty)
        }
        if !steps.isEmpty || store.openRounds.count > 1 {
            Section {
                ForEach(steps) { step in
                    if step.state == .open {
                        OpenRoundRow(store: store, round: step.round, player: step.player) {
                            TimelineView(.periodic(from: .now, by: 30)) { context in
                                StepRow(step: step, detail: detail, now: context.date, warning: step.player.flatMap { detail.earlierClash($0, in: step.round) }?.meetsShort)
                            }
                        } action: { sheet = .round(step.round) }
                        .growsInto(TournamentSheet.round(step.round), zoom)
                        .settling(step.player, settled)
                        .rowGround(.shade)
                    } else {
                        resultRow(step)
                    }
                }
                if store.openRounds.count > 1 { fillAll.rowGround(.shade) }
            } header: {
                CourtHeader(.tournamentMyPath)
            }
        }
    }

    private var fillAll: some View {
        let filled = store.openRounds.count { detail.pick(in: $0) != nil }
        return Button { sheet = .fill } label: {
            LabeledContent {
                Text(verbatim: "\(filled)/\(store.openRounds.count)").foregroundStyle(.quiet).rolling(filled)
            } label: {
                Text(.tournamentFillAll).font(.headline)
            }
            .chevron()
        }
        .growsInto(TournamentSheet.fill, zoom)
    }

    /// The result to wait for, once it is in: the last locked round of a tournament being played, as on the website.
    private var latest: TournamentDetail.Step? {
        guard detail.tournament.status == .live, let last = detail.rounds.last(where: { $0.locksAt <= store.now }) else { return nil }
        return detail.run(now: store.now).first { $0.round.id == last.id && $0.player != nil && ($0.state == .won || $0.state == .lost) }
    }

    /// A played round of my run, with the little animation for the latest result.
    private func resultRow(_ step: TournamentDetail.Step) -> some View {
        StepRow(step: step, detail: detail, animated: step.round.id == latest?.round.id ? "\(detail.me?.entryID.uuidString ?? "")/\(step.round.id)" : nil)
            .rowGround(step.state == .won || step.state == .inPlay ? .court : .shade)
    }

    // MARK: The champion prediction

    @ViewBuilder private var championSection: some View {
        let open = detail.championOpen(now: store.now), champion = detail.champion
        if open || champion != nil {
            let worth = "+\(String(localized: .stakePts(n: String(detail.tournament.category.bonusPoints)))) · \(String(localized: .tournamentChampionCounts))"
            Section {
                if open {
                    Button { sheet = .champion } label: {
                        if let champion {
                            PlayerLabel(player: champion, subtitle: worth, change: true)
                        } else {
                            RowLabel(title: String(localized: .tournamentPickChampion), subtitle: worth).chevron()
                        }
                    }
                    .growsInto(TournamentSheet.champion, zoom)
                } else if let champion {
                    let result: LocalizedStringResource = switch detail.championResult {
                    case "won": .shellResultWon
                    case "lost": .shellResultLost
                    default: .shellResultPending
                    }
                    AdaptiveStack(spacing: Space.item) {
                        FlagDisc(player: champion)
                        RowLabel(title: champion.name, subtitle: worth)
                        Text(result).chip()
                    }
                }
            } header: {
                CourtHeader(.tournamentChampion)
            }
        }
    }
}

/// A pick just saved drops into its place with a small spring, under a flash of light: once the sheet it was made in
/// has closed, and only if it changed.
private struct Settling: ViewModifier {
    private struct Drop { var scale = 1.0, light = 0.0 }
    let player: Player?
    /// Goes up when a sheet closes on a change that was saved.
    let settled: Int
    @State private var shown: Player?
    @State private var drops = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .keyframeAnimator(initialValue: Drop(), trigger: drops) { view, drop in
                view
                    .scaleEffect(reduceMotion ? 1 : drop.scale)
                    .background { Rectangle().fill(.white.opacity(drop.light)).padding(.horizontal, -Space.card).padding(.vertical, -Space.row) }
            } keyframes: { _ in
                KeyframeTrack(\.scale) {
                    CubicKeyframe(1.05, duration: 0.12)
                    SpringKeyframe(1, duration: 0.6, spring: .bouncy)
                }
                KeyframeTrack(\.light) {
                    CubicKeyframe(0.3, duration: 0.12)
                    CubicKeyframe(0, duration: 0.8)
                }
            }
            .onAppear { shown = player }
            .onChange(of: settled) {
                if player != nil, player != shown { drops += 1 }
                shown = player
            }
    }
}

extension View {
    func settling(_ player: Player?, _ settled: Int) -> some View { modifier(Settling(player: player, settled: settled)) }
}

/// A round still open: tap to pick or change, hold to remove. Greyed while its pick is being removed.
struct OpenRoundRow<Label: View>: View {
    let store: TournamentStore
    let round: Round
    let player: Player?
    @ViewBuilder let label: Label
    let action: () -> Void

    var body: some View {
        Button(action: action) { label }
            .disabled(store.saving != nil)
            .opacity(store.saving == round.id ? 0.5 : 1)
            .contextMenu {
                if player != nil { Button(.tournamentRemove, role: .destructive) { Task { await store.clear(round) } } }
            }
    }
}

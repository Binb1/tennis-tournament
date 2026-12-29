import SwiftUI

/// "My picks" tab: the round to pick for, then my run, then the champion prediction. Rows open a sheet of the page.
struct MyPickView: View {
    let store: TournamentStore
    let detail: TournamentDetail
    /// Goes up when a sheet closes on a change that was saved.
    let settled: Int
    @Binding var sheet: TournamentSheet?
    @Binding var pickInView: Bool

    var body: some View {
        if detail.me == nil {
            Section { Text(detail.tournament.status == .registration ? .tournamentJoinFirst : .tournamentNotJoined) }
            stake
        } else if detail.players.isEmpty {
            Section {
                Text(.tournamentDrawNotPublished)
                if let round = store.openRounds.first { LockRow(round: round, points: detail.points(for: round)) }
            }
            stake
        } else {
            standing
            if let latest, !store.openRounds.isEmpty { Section { resultRow(latest) } }
            if let round = store.openRounds.first { current(round) }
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
            Section { RowLabel(title: String(localized: .tournamentWinner), subtitle: String(localized: .pickWonBody)) }
        } else if !detail.alive {
            let round = roundName(detail.eliminatedRound?.name ?? "")
            Section {
                RowLabel(title: String(localized: .tournamentEliminated), subtitle: String(localized: .tournamentEliminatedAt(round: round)))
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

    // MARK: The current round

    @ViewBuilder private func current(_ round: Round) -> some View {
        Section {
            if let player = detail.pick(in: round) {
                OpenRoundRow(store: store, round: round, player: player, settled: settled) {
                    PickedMatch(player: player, round: round, detail: detail)
                } action: { sheet = .round(round) }
            } else {
                HStack(spacing: Space.item) {
                    FlagDisc(player: nil)
                    Text(.tournamentNoPickYet).font(.subheadline)
                }
                Button(.pickPlayer) { sheet = .round(round) }
                    .buttonStyle(.primary)
                    .onScrollVisibilityChange(threshold: 0.3) { pickInView = $0 }
                    .onDisappear { pickInView = true }
            }
            LockRow(round: round, points: detail.points(for: round))
            if store.openRounds.count > 1 {
                let filled = store.openRounds.count { detail.pick(in: $0) != nil }
                Button { sheet = .fill } label: {
                    LabeledContent {
                        Text(verbatim: "\(filled)/\(store.openRounds.count)").foregroundStyle(.quiet).rolling(filled)
                    } label: {
                        Text(.tournamentFillAll).fontWeight(.semibold)
                    }
                    .chevron()
                }
            }
        } header: {
            Text(roundName(round.name)).font(.display(28, relativeTo: .title)).textCase(.uppercase).accessibilityAddTraits(.isHeader)
        }
    }

    // MARK: My run

    @ViewBuilder private var run: some View {
        // The open round has its own card above: it does not come back as the first row of the run.
        let steps = detail.run(now: store.now).filter {
            !($0.state == .open && $0.round.id == store.openRounds.first?.id) && !($0.round.id == latest?.round.id && !store.openRounds.isEmpty)
        }
        if !steps.isEmpty {
            Section {
                ForEach(steps) { step in
                    if step.state == .open {
                        OpenRoundRow(store: store, round: step.round, player: step.player, settled: settled) {
                            TimelineView(.periodic(from: .now, by: 30)) { context in
                                openLabel(step, now: context.date)
                            }
                        } action: { sheet = .round(step.round) }
                    } else {
                        resultRow(step)
                    }
                }
            } header: {
                CourtHeader(.tournamentMyPath)
            }
        }
    }

    @ViewBuilder private func openLabel(_ step: TournamentDetail.Step, now: Date) -> some View {
        let left = formatLeft(step.round.locksAt.timeIntervalSince(now))
        if let player = step.player {
            let when = String(localized: .tournamentsLocksIn(name: roundName(step.round.name), left: left))
            let clash = detail.earlierClash(player, in: step.round)
            PlayerLabel(player: player, subtitle: when, warnings: clash.map { [$0.meetsShort] } ?? [], change: true)
        } else {
            HStack(spacing: Space.item) {
                FlagDisc(player: nil)
                RowLabel(title: roundName(step.round.name), subtitle: String(localized: .tournamentRunLocksIn(left: left))).chevron()
            }
        }
    }

    /// The result to wait for, once it is in: the last locked round of a tournament being played, as on the website.
    private var latest: TournamentDetail.Step? {
        guard detail.tournament.status == .live, let last = detail.rounds.last(where: { $0.locksAt <= store.now }) else { return nil }
        return detail.run(now: store.now).first { $0.round.id == last.id && $0.player != nil && ($0.state == .won || $0.state == .lost) }
    }

    /// A played round of my run: who, how it went, and for the latest result the little animation.
    private func resultRow(_ step: TournamentDetail.Step) -> some View {
        let kind: PixelResult.Kind? = step.round.id == latest?.round.id ? (step.state == .won ? .won : .lost) : nil
        return AdaptiveStack(spacing: Space.item) {
            StepRow(step: step)
            if let kind { PixelResult(kind: kind, id: "\(detail.me?.entryID.uuidString ?? "")/\(step.round.id)") }
        }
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
                } else if let champion {
                    let result: LocalizedStringResource = switch detail.championResult {
                    case "won": .shellResultWon
                    case "lost": .shellResultLost
                    default: .shellResultPending
                    }
                    HStack(spacing: Space.item) {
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

/// A round of a run: who was picked, and how it went.
struct StepRow: View {
    let step: TournamentDetail.Step

    var body: some View {
        let round = roundName(step.round.name)
        AdaptiveStack(spacing: Space.item) {
            FlagDisc(player: step.player)
            if step.state == .inPlay {
                RowLabel(title: step.player?.name ?? round, subtitle: "\(round) · \(step.word)")
                LiveDot()
            } else {
                RowLabel(title: step.player?.name ?? round, subtitle: step.player == nil ? nil : round)
                Text(step.word).chip().layoutPriority(1)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// My pick of the round to play, as a match: my player, when he plays, and who he meets.
private struct PickedMatch: View {
    let player: Player
    let round: Round
    let detail: TournamentDetail
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize >= .xxxLarge {
            PlayerLabel(player: player, subtitle: detail.matchLine(player, in: round), change: true)
        } else {
            let match = detail.match(of: player, in: round)
            HStack(alignment: .top, spacing: 8) {
                side(player)
                VStack(spacing: 2) {
                    if let match, match.status == .live {
                        HStack(spacing: 7) { LiveDot(); Text(.matchLive) }.chip()
                    } else if let match, match.status == .done {
                        Text(match.score ?? "").font(.headline).monospacedDigit().multilineTextAlignment(.center)
                    } else if let date = match?.scheduledAt {
                        if let hour = formatMatchHour(date) { Text(hour).font(.display(32)).monospacedDigit() }
                        Text(formatMatchDay(date)).font(.subheadline).foregroundStyle(.quiet)
                    }
                    Text(.tournamentChange).chip().padding(.top, 6)
                }
                .fixedSize(horizontal: true, vertical: false)
                .frame(minHeight: 60)
                side(match?.playerIDs.first { $0 != player.id }.flatMap { detail.draw.players[$0] })
            }
            .padding(.vertical, 6)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: [player.name, detail.matchLine(player, in: round)].compactMap { $0 }.joined(separator: ", ")))
            .accessibilityHint(Text(.tournamentChange))
        }
    }

    private func side(_ player: Player?) -> some View {
        VStack(spacing: 8) {
            FlagDisc(player: player, size: 60)
            VStack(spacing: 1) {
                Text(player?.name ?? String(localized: .matchTbd)).font(.subheadline.weight(.semibold)).lineLimit(2)
                if let ranking = player?.ranking { Text(verbatim: "#\(ranking)").font(.footnote).monospacedDigit().foregroundStyle(.quiet) }
            }
            .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }
}

/// A pick just saved drops into its place with a small spring, under a flash of the accent: once the sheet it was made in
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
                    .background { Rectangle().fill(.ball.opacity(drop.light)).padding(.horizontal, -Space.card).padding(.vertical, -Space.row) }
            } keyframes: { _ in
                KeyframeTrack(\.scale) {
                    CubicKeyframe(1.08, duration: 0.12)
                    SpringKeyframe(1, duration: 0.6, spring: .bouncy)
                }
                KeyframeTrack(\.light) {
                    CubicKeyframe(0.4, duration: 0.12)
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

/// A round still open: tap to pick or change, hold to remove. Greyed while its pick is being removed.
private struct OpenRoundRow<Label: View>: View {
    let store: TournamentStore
    let round: Round
    let player: Player?
    let settled: Int
    @ViewBuilder let label: Label
    let action: () -> Void

    var body: some View {
        Button(action: action) { label }
            .modifier(Settling(player: player, settled: settled))
            .disabled(store.saving != nil)
            .opacity(store.saving == round.id ? 0.5 : 1)
            .contextMenu {
                if player != nil { Button(.tournamentRemove, role: .destructive) { Task { await store.clear(round) } } }
            }
    }
}

/// When a round locks: time left (live seconds in the last hour), the date here, and the points for winning it.
struct LockRow: View {
    let round: Round
    let points: Int
    /// A later round's lock follows the order of play: only an estimate until then.
    var planned = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let left = round.locksAt.timeIntervalSince(context.date)
            let title = String(localized: .tournamentRunLocksIn(left: formatLeft(left, seconds: left < 3600)))
            VStack(spacing: 0) {
                AdaptiveStack(spacing: Space.item) {
                    VStack(alignment: .leading, spacing: Space.line) {
                        Text(title).font(.headline).rolling(title, down: true)
                        SecondLine(formatDateTime(round.locksAt) + (planned ? String(localized: .tournamentPlannedNote) : ""))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Text(verbatim: "+\(String(localized: .stakePts(n: String(points))))").monospacedDigit().chip()
                }
                .accessibilityElement(children: .combine)
                // The last hour of the round to play, as on the website.
                if !planned, left > 0, left < 3600 { BallBoyRun() }
            }
        }
    }
}

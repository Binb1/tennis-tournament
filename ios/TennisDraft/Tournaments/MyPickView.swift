import SwiftUI

/// "My picks" tab: the round to pick for, then my run, then the champion prediction. Rows open a sheet of the page.
struct MyPickView: View {
    let store: TournamentStore
    let detail: TournamentDetail
    @Binding var sheet: TournamentSheet?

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
            if let round = store.openRounds.first { current(round) }
            stake
            run
            championSection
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
        let player = detail.pick(in: round)
        Section {
            // The result just in, with its animation, above the next pick: no scrolling to see it.
            if let latest { resultRow(latest) }
            if let player {
                OpenRoundRow(store: store, round: round, player: player) {
                    PlayerLabel(player: player, subtitle: detail.matchLine(player, in: round), change: true)
                } action: { sheet = .round(round) }
            } else {
                Text(.tournamentNoPickYet)
            }
            LockRow(round: round, points: detail.points(for: round))
        } header: {
            Text(roundName(round.name)).font(.display(30, relativeTo: .title)).textCase(.uppercase).courtText()
        }
        if player == nil {
            Section {
                PrimaryButton(title: .pickPlayer) { sheet = .round(round) }
                    .onCourtRow()
            }
        }
        if store.openRounds.count > 1 {
            let filled = store.openRounds.count { detail.pick(in: $0) != nil }
            Section {
                Button { sheet = .fill } label: {
                    LabeledContent {
                        Text(verbatim: "\(filled)/\(store.openRounds.count)").monospacedDigit().foregroundStyle(.quiet)
                    } label: {
                        Text(.tournamentFillAll).fontWeight(.semibold)
                    }
                }
            }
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
                        OpenRoundRow(store: store, round: step.round, player: step.player) {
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
            AdaptiveStack(spacing: Space.item) {
                RowLabel(title: roundName(step.round.name), subtitle: String(localized: .tournamentRunLocksIn(left: left)))
                Text(.pickPlayer).font(.subheadline.weight(.semibold)).foregroundStyle(.tint)
            }
            .foregroundStyle(Color.primary)
        }
    }

    /// The result to wait for, once it is in: the last locked round of a tournament being played, as on the website.
    private var latest: TournamentDetail.Step? {
        guard detail.tournament.status == .live, let last = detail.rounds.last(where: { $0.locksAt <= store.now }) else { return nil }
        return detail.run(now: store.now).first { $0.round.id == last.id && $0.player != nil && ($0.state == .won || $0.state == .lost) }
    }

    /// A played round of my run: who, how it went, and for the latest result the little animation.
    private func resultRow(_ step: TournamentDetail.Step) -> some View {
        let round = roundName(step.round.name)
        let kind: PixelResult.Kind? = step.round.id == latest?.round.id ? (step.state == .won ? .won : .lost) : nil
        return AdaptiveStack(spacing: Space.item) {
            RowLabel(title: step.player?.title ?? round, subtitle: step.player == nil ? nil : round, value: step.word)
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
                            RowLabel(title: String(localized: .tournamentPickChampion), subtitle: worth).foregroundStyle(.tint)
                        }
                    }
                } else if let champion {
                    let result: LocalizedStringResource = switch detail.championResult {
                    case "won": .shellResultWon
                    case "lost": .shellResultLost
                    default: .shellResultPending
                    }
                    RowLabel(title: champion.title, subtitle: worth, value: String(localized: result))
                }
            } header: {
                CourtHeader(.tournamentChampion)
            }
        }
    }
}

/// A round still open: tap to pick or change, swipe to remove. Greyed while its pick is being removed.
private struct OpenRoundRow<Label: View>: View {
    let store: TournamentStore
    let round: Round
    let player: Player?
    @ViewBuilder let label: Label
    let action: () -> Void

    var body: some View {
        Button(action: action) { label }
            .disabled(store.saving != nil)
            .opacity(store.saving == round.id ? 0.5 : 1)
            .swipeActions(allowsFullSwipe: false) {
                if player != nil {
                    Button(.tournamentRemove, role: .destructive) { Task { await store.clear(round) } }.tint(Color(hex: 0xa8312b)) // deep red under white text
                }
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
            VStack(spacing: 0) {
                RowLabel(
                    title: String(localized: .tournamentRunLocksIn(left: formatLeft(left, seconds: left < 3600))),
                    subtitle: formatDateTime(round.locksAt) + (planned ? String(localized: .tournamentPlannedNote) : ""),
                    value: "+\(String(localized: .stakePts(n: String(points))))"
                )
                .monospacedDigit()
                // The last hour of the round to play, as on the website.
                if !planned, left > 0, left < 3600 { BallBoyRun() }
            }
        }
    }
}

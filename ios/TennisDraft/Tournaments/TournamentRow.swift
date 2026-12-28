import SwiftUI

/// Picks are open during registration (round 1 only) and live.
func pickable(_ tournament: Tournament, _ round: Round?) -> Round? {
    guard let round, tournament.status == .live || round.idx == 1 else { return nil }
    return round
}

/// The category as a small coloured mark, with its name.
struct CategoryBadge: View {
    let category: Category

    var body: some View {
        Text(category.label)
            .font(.caption.bold())
            .foregroundStyle(.black.opacity(0.85))
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(category.color, in: .capsule)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A tournament in the list: name, dates, category, and my state on the trailing side.
struct TournamentRow: View {
    let tournament: Tournament
    let list: TournamentList
    let now: Date

    var body: some View {
        let me = list.mine[tournament.id]
        let open = pickable(tournament, list.openRound[tournament.id])
        let left = open.map { $0.locksAt.timeIntervalSince(now) } ?? 0
        NavigationLink(value: tournament) {
            VStack(alignment: .leading, spacing: 6) {
                AdaptiveStack(spacing: 8) {
                    Text(title).font(.headline)
                    Spacer(minLength: 8)
                    if let me { MyState(tournament: tournament, me: me).fixedSize() }
                }
                Text("\(tournament.tour) · \(formatDate(tournament.startsAt)) · \(String(localized: .tournamentsJoinedCount(count: tournament.entryCount)))")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Flow {
                    Text(tournament.statusLabel).font(.caption.bold()).foregroundStyle(.secondary)
                    if tournament.test {
                        Tag(text: String(localized: .tournamentsTest), color: .orange)
                    } else {
                        CategoryBadge(category: tournament.category)
                        Text(verbatim: "\(tournament.category.maxPoints(rounds: roundsOfDraw(tournament.drawSize))) pts")
                            .font(.caption.bold()).foregroundStyle(.secondary)
                    }
                }
                if let open, left > 0 {
                    Text(.tournamentsLocksIn(name: roundName(open.name), left: formatLeft(left)))
                        .font(.footnote.bold())
                }
                if me == nil, tournament.status == .live, tournament.lateJoin, open != nil, left > 0 {
                    Text(.tournamentsLateJoinOpen).font(.footnote).foregroundStyle(.secondary)
                }
                if let me {
                    MyPickLine(me: me, last: list.lastPicks[me.entryID], open: left > 0 ? open : nil)
                }
            }
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)
        }
    }

    private var title: String { [tournament.flag, tournament.name].compactMap { $0 }.joined(separator: " ") }
}

private struct MyState: View {
    let tournament: Tournament
    let me: EntryStatus

    var body: some View {
        if tournament.status == .registration {
            Tag(text: String(localized: .tournamentsStateJoined), color: .accentColor)
        } else if tournament.status == .finished && me.alive {
            Text(.tournamentsStateWinner).font(.caption.bold()).foregroundStyle(.black.opacity(0.85))
                .padding(.horizontal, 8).padding(.vertical, 2).background(Theme.ball, in: .capsule)
        } else if !me.alive {
            Tag(text: String(localized: .tournamentsStateOut))
        } else {
            Tag(text: String(localized: .tournamentsStateAlive), color: .green)
        }
    }
}

/// My pick on a card: the open round's pick (or a "no pick yet" alert), else my latest pick.
/// When I am out without a pick in the fatal round, say so.
private struct MyPickLine: View {
    let me: EntryStatus
    let last: LastPick?
    let open: Round?

    var body: some View {
        if me.alive, let open, !(last?.picked.contains(open.id) ?? false) {
            HStack(spacing: 4) {
                Image(systemName: "exclamationmark.circle.fill")
                Text(.tournamentsNoPickYet(round: roundName(open.name)))
            }
            .font(.footnote.bold())
            .foregroundStyle(.orange)
        } else if !me.alive, last?.roundIdx != me.eliminatedRound {
            HStack(spacing: 8) {
                Text(.tournamentsNoPickAtLock)
                ResultTag(result: "lost")
            }
            .font(.footnote)
        } else if let last {
            Flow(spacing: 6) {
                Text(.tournamentsYourPick(round: roundName(last.roundName))).foregroundStyle(.secondary)
                Text([Flag.emoji(last.country), last.player].compactMap { $0 }.joined(separator: " ")).bold()
                ResultTag(result: last.result)
            }
            .font(.footnote)
        }
    }
}

/// A player's result in a round: a dot and a word.
struct ResultTag: View {
    let result: String?

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: result == nil ? "circle" : "circle.fill")
                .imageScale(.small)
                .foregroundStyle(result == "won" ? .green : result == "lost" ? .secondary : .secondary)
            Text(result == "won" ? .shellResultWon : result == "lost" ? .shellResultLost : .shellResultPending)
                .foregroundStyle(.secondary)
        }
        .font(.caption.bold())
    }
}

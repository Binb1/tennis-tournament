import SwiftUI

/// A tournament of the year: where it is and what it gave me, what it is, then how far I went or when it starts, with what there is to do.
/// It opens the tournament, where its picks are. It is in the colour of its court, and as high as the others.
struct StopCard: View {
    let stop: Stop
    let list: TournamentList
    let now: Date
    @Environment(\.dynamicTypeSize) private var typeSize

    private var tournament: Tournament { stop.tournament }

    var body: some View {
        let mood = list.mood(of: tournament), round = list.roundToPick(in: tournament, now: now)
        let button = round != nil || stop.entry == nil && list.canJoin(tournament)
        NavigationLink(value: OpenedTournament(tournament: tournament, mood: mood)) {
            VStack(alignment: .leading, spacing: 3) {
                title
                AdaptiveStack(spacing: 7) {
                    CategoryChip(tournament: tournament)
                    let surface = tournament.court.id.surface
                    HStack(spacing: 6) {
                        Circle().fill(surface.color).stroke(.white, lineWidth: 2).frame(width: 11, height: 11)
                        Text(surface.name)
                    }
                }
                AdaptiveStack(spacing: Space.item) {
                    words(round).frame(maxWidth: .infinity, alignment: .leading)
                    // The button is over the card: here is its place.
                    if button { action(round, mood).layoutPriority(1).hidden() } else if let aside { Text(aside).foregroundStyle(.quiet) }
                }
                .frame(minHeight: 44)
            }
            .font(.subheadline)
            .padding(.horizontal, Space.card).padding(.top, 10).padding(.bottom, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .contentShape(.card)
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(.plain)
        .overlay(alignment: typeSize.isAccessibilitySize ? .bottomLeading : .bottomTrailing) {
            if button { action(round, mood).frame(minHeight: 44).padding(.horizontal, Space.card).padding(.bottom, 8) }
        }
        .pane()
        .environment(\.theme, stop.ground.theme)
    }

    private var title: some View {
        AdaptiveStack(alignment: .firstTextBaseline, spacing: Space.item) {
            Text(stop.place).font(.display(32, relativeTo: .title)).textCase(.uppercase).lineLimit(1).minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let run = stop.run {
                Text("\(Text(run.points, format: .number).font(.display(32, relativeTo: .title))) \(Text(.seasonPts))").layoutPriority(1)
            }
        }
    }

    private func words(_ round: Round?) -> some View {
        HStack(spacing: 7) {
            if stop.isOn, round == nil { OnNow() }
            if typeSize.isAccessibilitySize {
                Text(state(round))
            } else {
                // Beside the button, on one line or two.
                ViewThatFits(in: .horizontal) { Text(state(round)).lineLimit(1); Text(state(round).replacing(" · ", with: "\n")).lineLimit(2).minimumScaleFactor(0.7) }
            }
        }
    }

    /// What there is to do.
    @ViewBuilder private func action(_ round: Round?, _ mood: ArenaMood) -> some View {
        if round != nil {
            NavigationLink(value: OpenedTournament(tournament: tournament, mood: mood, picks: true)) {
                Text(.pickPlayer).font(.headline).foregroundStyle(.ballInk).padding(.horizontal, 18).frame(minHeight: 44).background(.ball, in: .capsule)
            }
            .buttonStyle(.pressable)
        } else {
            JoinChip(tournament: tournament)
        }
    }

    /// With nothing to do: that I am in it, or the day it started.
    private var aside: String? {
        tournament.status == .registration ? stop.entry == nil ? nil : String(localized: .tournamentsStateJoined) : tournament.startsAt?.formatted(.dateTime.day().month(.abbreviated))
    }

    /// What there is to do first; then when it starts and what it can give, or how far I went.
    private func state(_ toPick: Round?) -> String {
        if let toPick { return "\(roundName(toPick.name)) · \(String(localized: .tournamentsLeftToPick(left: formatLeft(toPick.locksAt.timeIntervalSince(now)))))" }
        guard tournament.status == .registration else { return Self.state(of: stop) }
        let worth = tournament.category.maxPoints(rounds: Category.rounds(ofDraw: tournament.drawSize))
        return [tournament.startsAt?.formatted(.dateTime.day().month(.abbreviated)) ?? String(localized: .commonDateTbd), String(localized: .stakeUpTo(max: "\(worth)")).lowercased()].joined(separator: " · ")
    }

    /// Where I stand in it: "Joined", "Out · Quarter-finals".
    static func state(of stop: Stop) -> String {
        guard let entry = stop.entry else { return String(localized: stop.isOn && stop.tournament.lateJoin ? .tournamentsLateJoinOpen : .tournamentsNotJoined) }
        if stop.tournament.status == .registration { return String(localized: .tournamentsStateJoined) }
        if entry.alive { return String(localized: stop.isOver ? .tournamentsStateWinner : .tournamentsStateAlive) }
        guard let last = stop.run?.steps.last, last.player != nil else { return String(localized: .tournamentsNoPickAtLock) }
        return "\(String(localized: .tournamentsStateOut)) · \(roundName(last.round))"
    }
}

/// To the page where I join.
struct JoinChip: View {
    let tournament: Tournament

    var body: some View {
        NavigationLink(value: OpenedTournament(tournament: tournament)) { Text(.tournamentsJoin).chip().contentShape(.rect.inset(by: -7)) }.buttonStyle(.pressable)
    }
}

extension TournamentList {
    /// Sign-ups are open, or still are while it is played.
    func canJoin(_ tournament: Tournament) -> Bool {
        mine[tournament.id] == nil && (tournament.status == .registration || tournament.status == .live && tournament.lateJoin && openRound[tournament.id] != nil)
    }
}

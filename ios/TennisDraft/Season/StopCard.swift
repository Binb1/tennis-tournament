import SwiftUI

/// The chosen stop of my season in two lines: where it is and what it gave me, then what it is and how far I went, or when it starts.
/// It opens the tournament, where its picks are. The same height for every stop: the globe over it does not move.
struct StopCard: View {
    let stop: Stop
    let list: TournamentList
    let now: Date
    /// One of the stops has a button to pick: the others leave its place empty.
    let room: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    private var tournament: Tournament { stop.tournament }

    var body: some View {
        let mood = list.mood(of: tournament), round = list.roundToPick(in: tournament, now: now)
        VStack(spacing: 14) {
            HStack(spacing: Space.item) {
                NavigationLink(value: OpenedTournament(tournament: tournament, mood: mood)) { words(round).frame(maxHeight: .infinity) }
                if stop.entry == nil, list.canJoin(tournament) { JoinChip(tournament: tournament) }
            }
            if round != nil {
                NavigationLink(value: OpenedTournament(tournament: tournament, mood: mood, picks: true)) { Text(.pickPlayer) }.buttonStyle(.primary)
            }
        }
        .padding(.horizontal, Space.card).padding(.vertical, Space.row)
        .frame(minHeight: room && !typeSize.isAccessibilitySize ? 148 : 0)
        .id(stop.id).transition(.opacity)
    }

    private func words(_ round: Round?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            AdaptiveStack(alignment: .firstTextBaseline, spacing: Space.item) {
                Text(stop.place).font(.display(34, relativeTo: .title)).textCase(.uppercase).lineLimit(1).minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader)
                if let run = stop.run {
                    Text("\(Text(run.points, format: .number).font(.display(34, relativeTo: .title))) \(Text(.seasonPts).font(.subheadline))").layoutPriority(1)
                }
            }
            AdaptiveStack(spacing: 7) {
                if stop.isOn, round == nil { OnNow() }
                CategoryChip(tournament: tournament)
                let surface = tournament.court.id.surface, dot = Circle().fill(surface.color).stroke(.white, lineWidth: 2).frame(width: 11, height: 11)
                let long = Text(state(round)), short = Text(state(round, short: true))
                if typeSize.isAccessibilitySize {
                    HStack(spacing: 6) { dot; Text(surface.name) }
                    long
                } else {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 6) { dot; Text(surface.name); long.padding(.leading, 4) }
                        HStack(spacing: 6) { dot; Text(surface.name); short.padding(.leading, 4) }
                        HStack(spacing: 6) { dot; short.minimumScaleFactor(0.7) }
                    }
                    .lineLimit(1)
                }
            }
            .font(.subheadline)
        }
        .accessibilityElement(children: .combine)
    }

    /// What there is to do first; then when it starts and what it can give, or how far I went.
    private func state(_ toPick: Round?, short: Bool = false) -> String {
        if let toPick { return "\(short ? roundShort(toPick.name) : roundName(toPick.name)) · \(String(localized: .tournamentsLeftToPick(left: formatLeft(toPick.locksAt.timeIntervalSince(now)))))" }
        guard tournament.status == .registration else { return Self.state(of: stop, short: short) }
        let worth = tournament.category.maxPoints(rounds: Category.rounds(ofDraw: tournament.drawSize))
        return [tournament.startsAt?.formatted(.dateTime.day().month(.abbreviated)) ?? String(localized: .commonDateTbd), String(localized: .stakeUpTo(max: "\(worth)")).lowercased()].joined(separator: " · ")
    }

    /// Where I stand in it: "Joined", "Out · Quarter-finals".
    static func state(of stop: Stop, short: Bool = false) -> String {
        guard let entry = stop.entry else { return String(localized: stop.isOn && stop.tournament.lateJoin ? .tournamentsLateJoinOpen : .tournamentsNotJoined) }
        if stop.tournament.status == .registration { return String(localized: .tournamentsStateJoined) }
        if entry.alive { return String(localized: stop.isOver ? .tournamentsStateWinner : .tournamentsStateAlive) }
        guard let last = stop.run?.steps.last, last.player != nil else { return String(localized: .tournamentsNoPickAtLock) }
        return "\(String(localized: .tournamentsStateOut)) · \(short ? roundShort(last.round) : roundName(last.round))"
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

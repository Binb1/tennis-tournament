import SwiftUI

/// A card that is my half of a court, seen from above: the net is its upper edge, then the two service boxes and the back of
/// the court. The lines of the court are the grid of the card. Under the baseline, in the shade, what is beside the court.
struct HalfCourt<Left: View, Right: View, Back: View, Beside: View>: View {
    @ViewBuilder let left: Left
    @ViewBuilder let right: Right
    @ViewBuilder let back: Back
    @ViewBuilder let beside: Beside
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                boxes
                Chalk()
                back
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Space.card).padding(.vertical, Space.row)
                Chalk().overlay(alignment: .bottom) { Chalk(upright: true).frame(height: 10) } // the baseline and its mark
            }
            .overlay { HStack { Chalk(upright: true); Spacer(); Chalk(upright: true) } }
            .padding(.horizontal, Space.row)
            .background { HStack { Color.shade.frame(width: Space.row); Spacer(); Color.shade.frame(width: Space.row) } }
            beside
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Space.row + Space.card).padding(.vertical, Space.header)
                .background(.shade)
        }
        .foregroundStyle(.white)
        .multilineTextAlignment(.leading)
        .pane()
    }

    private var boxes: some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        return layout {
            box { left }
            Chalk(upright: !stacked)
            box { right }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func box(@ViewBuilder _ words: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 0, content: words)
            .lineLimit(typeSize.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .padding(.leading, Space.card).padding(.trailing, 8).padding(.vertical, Space.header)
    }
}

/// A line of the court.
struct Chalk: View {
    var upright = false
    @Environment(\.cardScheme) private var scheme

    var body: some View {
        Rectangle().fill(.white.opacity(scheme == .dark ? 0.7 : 0.85))
            .frame(width: upright ? 2 : nil, height: upright ? nil : 2)
            .accessibilityHidden(true)
    }
}

// MARK: - The round to pick for

/// The round to pick for, on my half of the court: my player with his name as big as it fits, or the button to choose him.
struct PickCourt: View {
    let store: TournamentStore
    let detail: TournamentDetail
    let round: Round
    let settled: Int
    @Binding var sheet: TournamentSheet?
    @Binding var pickInView: Bool

    var body: some View {
        let player = detail.pick(in: round), points = "+\(String(localized: .stakePts(n: String(detail.points(for: round)))))"
        HalfCourt {
            Text(roundName(round.name)).font(.display(24, relativeTo: .title3)).textCase(.uppercase).accessibilityAddTraits(.isHeader)
            if player != nil { Text(points).font(.subheadline) }
        } right: {
            if let player { opponent(of: player) } else { Text(points).font(.display(24, relativeTo: .title3)).textCase(.uppercase) }
        } back: {
            VStack(spacing: 0) {
                if let player {
                    OpenRoundRow(store: store, round: round, player: player) { name(player) } action: { sheet = .round(round) }
                        .accessibilityLabel(Text(verbatim: [player.name, detail.matchLine(player, in: round)].compactMap { $0 }.joined(separator: ", ")))
                        .accessibilityHint(Text(.tournamentChange))
                } else {
                    noPick
                }
            }
            .settling(player, settled)
        } beside: {
            LockLine(round: round, toDo: player == nil)
        }
    }

    private var noPick: some View {
        // "No pick yet for this round." in big letters, then what happens without one.
        let text = String(localized: .tournamentNoPickYet), end = text.firstIndex(of: ".") ?? text.endIndex
        return VStack(alignment: .leading, spacing: Space.item) {
            Statement(title: String(text[..<end]), text: text[end...].dropFirst().trimmingCharacters(in: .whitespaces))
            Button(.pickPlayer) { sheet = .round(round) }
                .buttonStyle(.primary)
                .onScrollVisibilityChange(threshold: 0.3) { pickInView = $0 }
                .onDisappear { pickInView = true }
        }
        .padding(.bottom, 4)
    }

    private func name(_ player: Player) -> some View {
        let first = player.name == player.familyName ? nil : String(player.name.prefix { $0 != " " })
        return VStack(alignment: .leading, spacing: 0) {
            AdaptiveStack(spacing: Space.header) {
                HStack(spacing: Space.header) {
                    FlagDisc(player: player, size: 38)
                    Group {
                        if let first { Text(first).textCase(.uppercase) } else { Text(.tournamentMyPick) }
                    }
                    .font(.display(28, relativeTo: .title2)).lineLimit(1).minimumScaleFactor(0.7)
                    if let ranking = player.ranking { Text(verbatim: "#\(ranking)").font(.headline).monospacedDigit() }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(.tournamentChange).chip().fixedSize()
            }
            Text(player.familyName).font(.display(66)).textCase(.uppercase).lineLimit(1).minimumScaleFactor(0.3)
                .padding(.bottom, -6) // the font's own air
        }
    }

    /// Who he meets, and when; or how it goes.
    @ViewBuilder private func opponent(of player: Player) -> some View {
        let match = detail.match(of: player, in: round), other = detail.opponent(of: player, in: round)
        Text(.matchVs(opp: [other?.flag, other?.familyName ?? String(localized: .matchTbd)].compactMap { $0 }.joined(separator: " "))).font(.headline)
        if match?.status == .live {
            HStack(spacing: 7) { LiveDot(); Text(.matchLive) }.font(.subheadline)
        } else {
            let when = match?.score ?? match?.scheduledAt.map(formatMatchTime)
            Text(verbatim: [other?.ranking.map { "#\($0)" }, when].compactMap { $0 }.joined(separator: " · ")).font(.subheadline)
        }
    }
}

/// A few words in big letters, then a line about them.
struct Statement: View {
    let title: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ViewThatFits(in: .horizontal) {
                ForEach([34, 31, 28], id: \.self) { Text(title).font(.display($0)).lineLimit(1) }
                Text(title).font(.display(34)).lineSpacing(-5)
            }
            .textCase(.uppercase)
            Text(text).font(.subheadline)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - The time left

/// When a round locks: the day, and the time left in big figures (live seconds in the last hour, with the ball boy).
struct LockLine: View {
    let round: Round
    /// For winning it, when they are not said beside.
    var points: Int?
    /// A later round's lock follows the order of play: only an estimate until then.
    var planned = false
    /// I have no pick yet: the time is in yellow.
    var toDo = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let left = round.locksAt.timeIntervalSince(context.date)
            VStack(spacing: 0) {
                AdaptiveStack(spacing: Space.item) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(String(localized: .tournamentRunLocksIn(left: "")).trimmingCharacters(in: .whitespacesAndNewlines)).font(.headline)
                        Text(date).font(.footnote)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Countdown(left: left).foregroundStyle(toDo ? .ball : .white).layoutPriority(1)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: "\(String(localized: .tournamentRunLocksIn(left: formatLeft(left)))), \(date)"))
                if !planned, left > 0, left < 3600 { BallBoyRun() }
            }
        }
    }

    private var date: String {
        let day = round.locksAt.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute())
        let points = points.map { " · +\(String(localized: .stakePts(n: String($0))))" }
        return day + (planned ? String(localized: .tournamentPlannedNote) : "") + (points ?? "")
    }
}

/// "17h" in big figures, then "25min" in small ones, as on the card of a tournament.
private struct Countdown: View {
    let left: TimeInterval

    var body: some View {
        // In French the unit is apart, "17 h 25 min": here by a hair.
        let text = formatLeft(left, seconds: left < 3600).replacing("\u{a0}", with: "\u{200a}")
        let parts = text.matches(of: /[\d<]+\s?[^\d\s]+/).map { String($0.output) }
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(parts.first ?? text).font(.display(48, relativeTo: .largeTitle)).rolling(parts.first, down: true)
            if parts.count > 1 { Text(parts[1]).font(.display(24, relativeTo: .title2)).rolling(parts[1], down: true) }
        }
        .lineLimit(1).minimumScaleFactor(0.5)
        .padding(.vertical, -6) // the font's own air
    }
}

// MARK: - A round of a run

/// A round of a run: who was picked, and how it went.
struct StepRow: View {
    let step: TournamentDetail.Step
    let detail: TournamentDetail
    var now = Date.now
    /// A pick that is sure to lose.
    var warning: String?
    /// The result that has just come in: its little animation, played once for this pick.
    var animated: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        AdaptiveStack(spacing: Space.item) {
            HStack(spacing: Space.item) {
                Text(roundShort(step.round.name)).font(.display(30, relativeTo: .title2)).lineLimit(1).frame(minWidth: 44, alignment: .leading)
                if let player = step.player { FlagDisc(player: player, size: 38) }
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(step.player?.name ?? roundName(step.round.name)).font(.headline).strikethrough(step.state == .lost)
                if let line { Text(line).font(.footnote).foregroundStyle(.quiet) }
                if let warning { Text(warning).font(.footnote).foregroundStyle(.danger) }
            }
            .lineLimit(typeSize.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity, alignment: .leading)
            switch step.state {
            case .open: Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.quiet)
            case .inPlay: LiveDot()
            default:
                VStack(spacing: 2) {
                    if let animated { PixelResult(kind: step.state == .won ? .won : .lost, id: animated).padding(.top, -16) } // only the balls fly there
                    Text(step.word).font(.subheadline.weight(.semibold))
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: [
            roundName(step.round.name), step.player?.name, line, warning, step.state == .open || step.state == .inPlay ? nil : step.word,
        ].compactMap { $0 }.joined(separator: ", ")))
    }

    /// "beat Musetti · 6-4 6-3", "Locked · in play", "Locks in 2d 17h".
    private var line: String? {
        switch step.state {
        case .won, .lost:
            guard let player = step.player, let other = detail.opponent(of: player, in: step.round)?.familyName else { return roundName(step.round.name) }
            return [String(localized: step.state == .won ? .matchBeat(opp: other) : .matchBeatenBy(opp: other)), detail.match(of: player, in: step.round)?.score]
                .compactMap { $0 }.joined(separator: " · ")
        case .inPlay: return step.word
        case .open: return String(localized: .tournamentRunLocksIn(left: formatLeft(step.round.locksAt.timeIntervalSince(now))))
        case .missed, .waived: return nil
        }
    }
}

// MARK: - A place in a ranking

/// Where a player stands: his place in big figures, out of how many, and whether he is still in.
struct RankCourt: View {
    let title: LocalizedStringResource
    let row: Leaderboard.Ranked
    let count: Int
    let alive: Int
    let status: String
    /// A tap opens his page.
    var opens = false

    var body: some View {
        HalfCourt {
            Text(status).font(.headline)
        } right: {
            Text("\(Text(.tournamentStillAlive))  \(Text(verbatim: "\(alive)/\(count)").bold())").font(.subheadline)
        } back: {
            VStack(alignment: .leading, spacing: -6) {
                if opens { Text(title).font(.headline).chevron() } else { Text(title).font(.headline) }
                AdaptiveStack(alignment: .firstTextBaseline, spacing: Space.item) {
                    Text(verbatim: rankOrdinal(row.rank)).font(.display(92)).textCase(.uppercase).rolling(row.rank).lineLimit(1).minimumScaleFactor(0.5).layoutPriority(1)
                    Text(verbatim: String(localized: .profileOutOf(count: String(count))) + (row.tied ? String(localized: .tournamentTied) : "")).font(.headline)
                }
                .padding(.bottom, -8) // the font's own air
            }
        } beside: {
            Color.clear.frame(height: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

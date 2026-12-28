import SwiftUI

/// The Tournaments tab (src/pages/Tournaments.tsx): this week's categories, what to do, then the season by month.
struct TournamentsView: View {
    let userID: UUID
    @State private var list: TournamentList?
    @State private var error: String?
    @State private var chosenYear: Int?
    /// Months the player opened or closed by hand.
    @State private var opened: [String: Bool] = [:]

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            List {
                if let error, list == nil {
                    ErrorView(message: error, retry: load).listRowBackground(Color.clear)
                } else if let list {
                    if let error { Section { ErrorRow(message: error, retry: load) } }
                    content(list, now: context.date)
                } else {
                    LoadingView().listRowBackground(Color.clear)
                }
            }
        }
        .courtWash()
        .navigationTitle(.tournamentsTitle)
        .toolbar {
            if let list, years(list.tournaments).count > 1 {
                let rows = list.tournaments
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Picker(.tournamentsSeason, selection: Binding(get: { year(rows) }, set: { chosenYear = $0 })) {
                            ForEach(years(rows), id: \.self) { Text(String($0)).tag($0) }
                        }
                    } label: {
                        Text(String(year(rows))).bold()
                    }
                }
            }
        }
        .refreshable { await load() }
        .task { await load() }
    }

    @ViewBuilder private func content(_ list: TournamentList, now: Date) -> some View {
        let rows = list.tournaments
        let year = year(rows)
        if rows.isEmpty {
            ContentUnavailableView(String(localized: .tournamentsEmpty), systemImage: "trophy")
                .listRowBackground(Color.clear)
        }
        ToDo(list: list, now: now)
        ThisWeek(rows: rows, now: now)
        // Undated tournaments stay with the default season.
        let shown = rows.filter { $0.startsAt.map(yearOf) ?? defaultYear(rows) == year }
        let months = groupByMonth(shown, now: now)
        ForEach(Array(months.enumerated()), id: \.element.key) { i, month in
            let isOpen = month.current || (i == 0 && !months.contains { $0.current })
            Section {
                DisclosureGroup(
                    isExpanded: Binding(get: { opened[month.key] ?? isOpen }, set: { opened[month.key] = $0 })
                ) {
                    ForEach(month.list) { tournament in
                        TournamentRow(tournament: tournament, list: list, now: now)
                    }
                } label: {
                    HStack {
                        Text(month.title).font(.headline)
                        Spacer()
                        Text(month.list.count, format: .number).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private func load() async {
        do {
            list = try await TournamentList.load(userID: userID)
            error = nil
        } catch {
            if !wasCancelled(error) { self.error = error.localizedDescription }
        }
    }

    private func years(_ rows: [Tournament]) -> [Int] { Set(rows.compactMap { $0.startsAt.map(yearOf) }).sorted() }
    private func year(_ rows: [Tournament]) -> Int { chosenYear ?? defaultYear(rows) }

    private func yearOf(_ date: Date) -> Int { Calendar.current.component(.year, from: date) }

    // The calendar holds several seasons, one at a time: by default the one still being played (its earliest
    // tournament not finished yet), so the new season shows once the last one is over.
    private func defaultYear(_ rows: [Tournament]) -> Int {
        rows.filter { $0.status != .finished }.compactMap { $0.startsAt.map(yearOf) }.min() ?? yearOf(.now)
    }
}

private struct ErrorRow: View {
    let message: String
    let retry: () async -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(message, systemImage: "exclamationmark.triangle").foregroundStyle(.red)
            Button(.shellRetry) { Task { await retry() } }
        }
    }
}

/// The season's tournaments by month of start, in calendar order (soonest first); no start date goes last.
private func groupByMonth(_ rows: [Tournament], now: Date) -> [(key: String, title: String, current: Bool, list: [Tournament])] {
    func key(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month], from: d)
        return String(format: "%04d-%02d", c.year!, c.month!)
    }
    let sorted = rows.sorted { ($0.startsAt ?? .distantFuture) < ($1.startsAt ?? .distantFuture) }
    var groups: [(key: String, list: [Tournament])] = []
    for t in sorted {
        let k = t.startsAt.map(key) ?? "tbd"
        if let i = groups.firstIndex(where: { $0.key == k }) { groups[i].list.append(t) } else { groups.append((k, [t])) }
    }
    return groups.map { group in
        let title = group.list[0].startsAt.map { $0.formatted(.dateTime.month(.wide).year()).firstCapitalized }
            ?? String(localized: .commonDateTbd)
        return (group.key, title, group.key == key(now), group.list)
    }
}

private extension String {
    /// "mayo de 2026" becomes "Mayo de 2026": only the first letter.
    var firstCapitalized: String { prefix(1).uppercased() + dropFirst() }
}

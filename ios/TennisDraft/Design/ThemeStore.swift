import Foundation
import Supabase

/// The court the app paints, by the website's rule (src/lib/theme.ts): the Slam the player chose, else "dynamic":
/// the Masters 1000 being played, else the next Slam on the calendar.
@Observable
final class ThemeStore {
    /// The Slams in calendar order, with the day after each one ends (month × 100 + day).
    static let slams: [(id: Theme.ID, until: Int)] = [(.ao, 203), (.clay, 610), (.wimbledon, 716), (.usopen, 912)]

    /// The player's choice, one of the 4 Slams. nil is "dynamic".
    var slam = UserDefaults.standard.string(forKey: "theme").flatMap(Theme.ID.init) {
        didSet { UserDefaults.standard.set(slam?.rawValue, forKey: "theme") }
    }

    /// The Masters 1000 being played, remembered so the next launch paints it at once.
    private var liveMasters = UserDefaults.standard.string(forKey: "liveMasters").flatMap(Theme.ID.init) {
        didSet { UserDefaults.standard.set(liveMasters?.rawValue, forKey: "liveMasters") }
    }

    var dynamic: Theme.ID { liveMasters ?? Self.nextSlam() }
    var current: Theme { Theme[slam ?? dynamic] }

    func loadLiveMasters() async {
        let rows: [LiveTheme]? = try? await supabase.from("tournaments").select("theme")
            .eq("status", value: "live").eq("test", value: false).not("theme", operator: .is, value: "null")
            .order("starts_at", ascending: false).execute().value
        guard let rows else { return }
        let live = rows.compactMap { Theme.ID(rawValue: $0.theme) }
        liveMasters = live.first { id in !Self.slams.contains { $0.id == id } }
    }

    /// The Slam being played or coming next.
    static func nextSlam(_ date: Date = .now) -> Theme.ID {
        let day = Calendar.current.dateComponents([.month, .day], from: date)
        let today = day.month! * 100 + day.day!
        return slams.first { today < $0.until }?.id ?? .ao
    }
}

private nonisolated struct LiveTheme: Decodable {
    let theme: String
}

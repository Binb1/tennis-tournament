import SwiftUI

/// "My picks" tab. Filled in by a later PR (the pick, then filling every round).
struct MyPickView: View {
    let detail: TournamentDetail

    var body: some View {
        Section { Text(.tournamentTabPickHint).foregroundStyle(.secondary) }
    }
}

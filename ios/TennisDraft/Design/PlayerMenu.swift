import SwiftUI

/// What to do about another player: report (a draft e-mail to the website's contact address) or block (this phone only).
struct PlayerMenu<Label: View>: View {
    let id: UUID
    /// Their real name, even once blocked.
    let name: String
    /// Where they were seen, for the report: a tournament, a season, a league.
    let place: String
    @ViewBuilder let label: Label
    @Environment(BlockedPlayers.self) private var blocked
    @State private var draft: MailDraft?
    @State private var confirmBlock = false

    var body: some View {
        Menu {
            Button(.playerReport) {
                draft = MailDraft(subject: String(localized: .reportSubject), body: String(localized: .reportBody(player: name, place: place)))
            }
            if blocked.isBlocked(id) {
                Button(.settingsUnblock) { blocked.unblock(id.uuidString) }
            } else {
                Button(.playerBlock, role: .destructive) { confirmBlock = true }
            }
        } label: {
            label
        }
        .mailDraft($draft)
        .sheet(isPresented: $confirmBlock) {
            ConfirmSheet(
                title: String(localized: .playerBlockTitle), message: String(localized: .playerBlockText), confirm: .playerBlockButton, destructive: true
            ) { blocked.block(id, name: name) }
        }
    }
}

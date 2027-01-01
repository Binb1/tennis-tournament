import SwiftUI

/// What to do about another player: report (a draft e-mail to the website's contact address) or block (this phone only). On a tap; or
/// on a long press, for the row of a ranking, which opens their page.
struct PlayerMenu<Label: View>: View {
    let id: UUID
    /// Their real name, even once blocked.
    let name: String
    /// Where they were seen, for the report: a tournament, a season, a league.
    let place: String
    /// For the owner of the league they were seen in.
    var remove: (() -> Void)?
    var opensPage = false
    @ViewBuilder let label: Label
    @Environment(BlockedPlayers.self) private var blocked
    @State private var draft: MailDraft?
    @State private var confirmBlock = false

    var body: some View {
        Group {
            if opensPage {
                NavigationLink(value: PlayerPage(id: id, name: name, place: place)) { label }.contextMenu { actions }
            } else {
                Menu { actions } label: { label }
            }
        }
        .mailDraft($draft)
        .sheet(isPresented: $confirmBlock) {
            ConfirmSheet(
                title: String(localized: .playerBlockTitle), message: String(localized: .playerBlockText), confirm: .playerBlockButton, destructive: true
            ) { blocked.block(id, name: name) }
        }
    }

    @ViewBuilder private var actions: some View {
        Button(.playerReport) {
            draft = MailDraft(subject: String(localized: .reportSubject), body: String(localized: .reportBody(player: name, place: place)))
        }
        if let remove { Button(.tournamentRemove, role: .destructive, action: remove) }
        if blocked.isBlocked(id) {
            Button(.settingsUnblock) { blocked.unblock(id.uuidString) }
        } else {
            Button(.playerBlock, role: .destructive) { confirmBlock = true }
        }
    }
}

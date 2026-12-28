import SwiftUI

/// The address the website uses for contact (src/pages/Sponsor.tsx).
enum Contact {
    static let email = "valtiebreak@outlook.com"
}

/// An e-mail to write: the player reads it in their mail app and sends it themselves.
struct MailDraft: Equatable {
    var subject = ""
    var body = ""
    /// The contact row of the settings, counted as on the website; a report is not.
    var isContact = false

    var url: URL? {
        var parts = URLComponents()
        parts.scheme = "mailto"
        parts.path = Contact.email
        parts.queryItems = [URLQueryItem(name: "subject", value: subject), URLQueryItem(name: "body", value: body)]
            .filter { !($0.value ?? "").isEmpty }
        return parts.url
    }
}

extension View {
    /// Opens the mail app on the draft when `draft` is set. With no mail app set up, shows the address to copy instead.
    func mailDraft(_ draft: Binding<MailDraft?>) -> some View { modifier(MailDraftSheet(draft: draft)) }
}

private struct MailDraftSheet: ViewModifier {
    @Binding var draft: MailDraft?
    @State private var noMail = false
    @State private var isContact = false
    @Environment(\.openURL) private var openURL

    func body(content: Content) -> some View {
        content
            .onChange(of: draft) {
                guard let draft, let url = draft.url else { return }
                isContact = draft.isContact
                self.draft = nil
                if isContact { Analytics.track(.sponsorContactClicked(via: "email")) }
                openURL(url) { accepted in noMail = !accepted }
            }
            .sheet(isPresented: $noMail) {
                ConfirmSheet(title: String(localized: .reportNoMailTitle), message: String(localized: .reportNoMailText(email: Contact.email)), confirm: .sponsorCopy, done: .sponsorCopied) {
                    UIPasteboard.general.string = Contact.email
                    if isContact { Analytics.track(.sponsorContactClicked(via: "copy")) }
                }
            }
    }
}

import SwiftUI

struct ProfileView: View {
    let profile: Profile

    var body: some View {
        CourtList {
            Section { RowLabel(title: profile.username, subtitle: String(localized: .welcomeUsername)) }
            Section { SignOutButton() }
        }
        .navigationTitle(.shellNavProfile)
    }
}

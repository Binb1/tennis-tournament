import SwiftUI

struct ProfileView: View {
    let profile: Profile

    var body: some View {
        CourtPage {
            PageTitle(eyebrow: .shellNavProfile, title: profile.username)
            SignOutButton()
        }
        .wordmarkBar()
    }
}

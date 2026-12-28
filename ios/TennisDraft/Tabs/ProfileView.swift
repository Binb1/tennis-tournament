import SwiftUI

struct ProfileView: View {
    let profile: Profile

    var body: some View {
        List {
            Section { Text(profile.username).font(.title2.bold()) }
            Section { SignOutButton() }
        }
        .courtWash()
        .navigationTitle(.shellNavProfile)
    }
}

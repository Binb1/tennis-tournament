import SwiftUI

/// The logo: TENNIS | DRAFT in a court's lines, the net between. It takes the text colour; size it with a width.
struct Wordmark: View {
    var body: some View {
        Image(.wordmark).resizable().scaledToFit().accessibilityLabel(Text(verbatim: "Tennis Draft"))
    }
}

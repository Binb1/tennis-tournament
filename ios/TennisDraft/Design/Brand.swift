import SwiftUI

/// The logo: TENNIS | DRAFT in a court's lines, the net between. It takes the text colour; size it with a width.
struct Wordmark: View {
    var body: some View {
        Image(.wordmark).resizable().scaledToFit().accessibilityLabel(Text(verbatim: "Tennis Draft"))
    }
}

/// The brand's dark ink and its cream.
enum StadiumLook { static let ink = Color(hex: 0x1d1a2b), cream = Color(hex: 0xfbf6ea) }

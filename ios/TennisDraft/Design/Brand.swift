import SwiftUI

extension Font {
    /// The brand's display font, Big Shoulders ExtraBold, for the few big titles and numbers. All other text is the system's font.
    static func display(_ size: CGFloat, relativeTo style: TextStyle = .largeTitle) -> Font {
        .custom("BigShoulders-ExtraBold", size: size, relativeTo: style)
    }
}

/// The logo: TENNIS | DRAFT in a court's lines, the net between. It takes the text colour; size it with a width.
struct Wordmark: View {
    var body: some View {
        Image(.wordmark).resizable().scaledToFit().accessibilityLabel(Text(verbatim: "Tennis Draft"))
    }
}

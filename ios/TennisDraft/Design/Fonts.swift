import SwiftUI

/// The app's two fonts, those of the website: Big Shoulders ExtraBold for the big titles and numbers, Archivo for all other
/// text. Here `.headline`, `.footnote` and the others are Archivo in the system's sizes: a screen writes them as usual,
/// Dynamic Type scales them, and `.weight()`, `.bold()` and `.monospacedDigit()` work on them.
extension Font {
    static func display(_ size: CGFloat, relativeTo style: TextStyle = .largeTitle) -> Font {
        .custom("BigShoulders-ExtraBold", size: size, relativeTo: style)
    }

    static func text(_ size: CGFloat, relativeTo style: TextStyle) -> Font { .custom("Archivo", size: size, relativeTo: style) }

    // These take the place of SwiftUI's own.
    static let title = text(28, relativeTo: .title)
    static let title2 = text(22, relativeTo: .title2)
    static let title3 = text(20, relativeTo: .title3)
    static let headline = text(17, relativeTo: .headline).weight(.semibold)
    static let body = text(17, relativeTo: .body)
    static let callout = text(16, relativeTo: .callout)
    static let subheadline = text(15, relativeTo: .subheadline)
    static let footnote = text(13, relativeTo: .footnote)
    static let caption = text(12, relativeTo: .caption)
    static let caption2 = text(11, relativeTo: .caption2)
}

extension View {
    /// Big letters start on the same line as the words above them: a big letter brings a big gap before it, "1" the biggest.
    func flush(_ text: String, _ size: CGFloat) -> some View {
        let font = CTFontCreateWithName("BigShoulders-ExtraBold" as CFString, UIFontMetrics(forTextStyle: .largeTitle).scaledValue(for: size), nil)
        var letters = Array(text.uppercased().utf16.prefix(1)), glyphs = [CGGlyph](repeating: 0, count: letters.count)
        CTFontGetGlyphsForCharacters(font, &letters, &glyphs, letters.count)
        let gap = CTFontGetBoundingRectsForGlyphs(font, .horizontal, glyphs, nil, glyphs.count).minX
        return padding(.leading, letters.isEmpty ? 0 : 1.4 - gap) // 1.4: the gap before the small words
    }
}

/// The text the system draws itself: the tab bar, the small titles of the bars and the search fields. (SwiftUI leaves the
/// system's font to its alerts and menus.)
@MainActor enum SystemText {
    static func useFonts() {
        let tabs = UITabBarAppearance()
        // One size whatever the text size, as the system does: the names sit against the icons.
        let names = UIFont(name: "Archivo-SemiBold", size: 11) ?? .systemFont(ofSize: 11)
        for layout in [tabs.stackedLayoutAppearance, tabs.inlineLayoutAppearance, tabs.compactInlineLayoutAppearance] {
            for state in [layout.normal, layout.selected] { state.titleTextAttributes = [.font: names] }
        }
        UITabBar.appearance().standardAppearance = tabs
        UITabBar.appearance().scrollEdgeAppearance = tabs
        UINavigationBar.appearance().titleTextAttributes = [.font: UIFont(name: "Archivo-SemiBold", size: 17) ?? .boldSystemFont(ofSize: 17)]
        let search = UIFont(name: "ArchivoRoman-Regular", size: 17).map { UIFontMetrics(forTextStyle: .body).scaledFont(for: $0) }
        UITextField.appearance(whenContainedInInstancesOf: [UISearchBar.self]).font = search
        UISearchTextField.appearance().hintColor = UIColor(.hint)
    }
}

private extension UISearchTextField {
    /// The colour of the hint of an empty field: SwiftUI's own is too faint, and cannot be changed from there.
    @objc dynamic var hintColor: UIColor? {
        get { nil }
        set { attributedPlaceholder = NSAttributedString(string: placeholder ?? "", attributes: [.foregroundColor: newValue ?? .placeholderText]) }
    }
}

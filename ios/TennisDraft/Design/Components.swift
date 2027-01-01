import SwiftUI

/// Rows on their way: cards as they will be, with breathing bars for words. They wait a moment: what comes at once, or while the
/// page is still opening, comes alone.
struct LoadingView: View {
    /// The rows of each card.
    var cards = [3, 4]
    @State private var late = false

    var body: some View {
        VStack(spacing: Space.card) {
            if late {
                ForEach(cards.indices, id: \.self) { card in
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(0..<cards[card], id: \.self) { row in
                            RowLabel(title: String(repeating: "x", count: 12 + 3 * row), subtitle: String(repeating: "x", count: 24 - 2 * row))
                                .padding(.horizontal, Space.card).padding(.vertical, Space.row)
                        }
                    }
                    .skeleton()
                    .pane()
                }
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity)
        .task {
            try? await Task.sleep(for: .seconds(0.8))
            withAnimation(.arrive) { late = true }
        }
        .onCourtRow()
    }
}

extension View {
    /// Stand-in content: grey shapes that breathe, read as "Loading".
    func skeleton() -> some View {
        redacted(reason: .placeholder).breathing(to: 0.5).allowsHitTesting(false)
            .accessibilityElement(children: .ignore).accessibilityLabel(Text(.shellLoading))
    }
}

/// Something could not load: why, and a retry.
struct ErrorRow: View {
    let message: String
    let retry: () async -> Void

    var body: some View {
        Section {
            Text(message)
            Button(.shellRetry) { Task { await retry() } }.fontWeight(.semibold)
        }
    }
}

struct SignOutButton: View {
    @Environment(Session.self) private var session

    var body: some View {
        Button(role: .destructive) { Task { await session.signOut() } } label: {
            Text(.authSignOut).foregroundStyle(.danger)
        }
    }
}

/// The content of a list row: a title, one line under it, and one value on the trailing side.
/// The title is bold over a second line, regular alone.
struct RowLabel: View {
    let title: String
    var subtitle: String?
    var value: String?

    var body: some View {
        AdaptiveStack(spacing: Space.item) {
            VStack(alignment: .leading, spacing: Space.line) {
                Text(title).font(subtitle == nil ? .body : .headline)
                if let subtitle { SecondLine(subtitle) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let value { Text(value).font(.subheadline).foregroundStyle(.quiet).rolling(value).layoutPriority(1) }
        }
        .accessibilityElement(children: .combine)
    }
}

extension View {
    /// The label of a row that opens a page.
    func chevron() -> some View {
        HStack(spacing: Space.item) {
            frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.quiet).accessibilityHidden(true)
        }
    }
}

/// A row with a choice in a menu.
struct MenuRow<Value: Hashable, Options: View>: View {
    let title: LocalizedStringResource
    @Binding var selection: Value
    let options: Options

    init(_ title: LocalizedStringResource, selection: Binding<Value>, @ViewBuilder options: () -> Options) {
        self.title = title
        _selection = selection
        self.options = options()
    }

    var body: some View {
        LabeledContent {
            Picker(selection: $selection) { options } label: { Text(title) }.pickerStyle(.menu).labelsHidden().padding(.vertical, -8).padding(.trailing, -Space.item)
        } label: {
            Text(title)
        }
    }
}

/// The place in a ranking, before the name. `digits`: the figures of the last place, so that the names line up.
struct Rank: View {
    let text: String
    var digits = 2

    var body: some View {
        Text(verbatim: text).font(.display(26, relativeTo: .headline)).monospacedDigit().lineLimit(1).frame(minWidth: 14 * CGFloat(max(2, digits)), alignment: .leading)
    }
}

/// A tournament's name in the navigation bar, smaller rather than cut, over one line about it.
struct PageTitle: View {
    let title: String
    var subtitle: String?

    var body: some View {
        VStack(spacing: 0) {
            Text(title).font(.display(22, relativeTo: .headline)).textCase(.uppercase).minimumScaleFactor(0.7)
            if let subtitle { Text(subtitle).font(.caption) }
        }
        .lineLimit(1)
        .foregroundStyle(.white)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// The line under a title. "vs Hurkacz (#28) · 29 Dec" that does not fit is cut at its last dot, not after it.
struct SecondLine: View {
    private let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            Text(text)
            if let dot = text.range(of: " · ", options: .backwards) {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach([text[..<dot.lowerBound], text[dot.upperBound...]], id: \.self) { Text($0).fixedSize(horizontal: false, vertical: true) }
                }
            } else {
                Text(text)
            }
        }
        .font(.subheadline)
        .foregroundStyle(.quiet)
    }
}

/// Items side by side; stacked at the accessibility text sizes, where they no longer fit in a line.
struct AdaptiveStack<Content: View>: View {
    var alignment = VerticalAlignment.center
    var spacing: CGFloat?
    @ViewBuilder let content: Content
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: spacing))
            : AnyLayout(HStackLayout(alignment: alignment, spacing: spacing))
        layout { content }
    }
}

/// A question before something happens, as a small sheet: an alert's message cannot be given a readable colour.
/// Confirm and Cancel are two buttons; confirming runs `action` and closes the sheet.
struct ConfirmSheet: View {
    let title: String
    var message: String?
    let confirm: LocalizedStringResource
    var cancel: LocalizedStringResource = .profileCancel
    var destructive = false
    /// Said in the button for a moment once it is done, before the sheet closes (a copy); nil closes at once.
    var done: LocalizedStringResource?
    let action: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var finished = false
    /// The height of the content, bars included: the sheet is as tall as that, and the large detent scrolls when it is not enough.
    @State private var height: CGFloat = 340

    var body: some View {
        CourtStack(inSheet: true) {
            CourtList {
                if let message { Section { Text(message).onCourtRow() } }
                Section {
                    VStack(spacing: Space.item) {
                        Button { tap() } label: { Text(finished ? done ?? confirm : confirm) }
                            .buttonStyle(destructive ? .destructive : .primary)
                        Button { dismiss() } label: { Text(cancel) }.buttonStyle(.secondary)
                    }
                    .onCourtRow()
                }
            }
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentSize.height + $0.contentInsets.top } action: { _, new in height = new }
            .pageTitle(title)
        }
        .sensoryFeedback(.success, trigger: finished) { _, new in new }
        .presentationDetents([.height(height), .large])
    }

    private func tap() {
        action()
        guard done != nil else { return dismiss() }
        finished = true
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            dismiss()
        }
    }
}

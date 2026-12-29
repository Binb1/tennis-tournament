import SwiftUI

/// The main action of a screen, white on the court. Shows a spinner while `busy`.
struct PrimaryButton: View {
    let title: LocalizedStringResource
    var busy = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .opacity(busy ? 0 : 1)
                .overlay { if busy { ProgressView().tint(.black) } }
        }
        .buttonStyle(.primary)
        .disabled(busy)
    }
}

/// A white capsule, for the main action or link on the court.
struct PrimaryButtonStyle: ButtonStyle {
    /// White, or the light red of what cannot be undone.
    var color = Color.white
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.black)
            .multilineTextAlignment(.center)
            .padding(.horizontal, Space.card)
            .frame(maxWidth: .infinity, minHeight: Space.button)
            .background(color, in: .capsule)
            .opacity(enabled ? configuration.isPressed ? 0.8 : 1 : 0.6)
    }
}

/// The other action beside the main one: a glass capsule of the same height.
struct SecondaryButtonStyle: PrimitiveButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button(action: configuration.trigger) {
            configuration.label.foregroundStyle(.white).frame(maxWidth: .infinity)
        }
        .buttonStyle(.glass)
        .controlSize(.extraLarge)
    }
}

extension PrimitiveButtonStyle where Self == SecondaryButtonStyle {
    static var secondary: Self { SecondaryButtonStyle() }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: Self { PrimaryButtonStyle() }
    static var destructive: Self { PrimaryButtonStyle(color: Color(hex: 0xffb3ab)) }
}

extension ShapeStyle where Self == Color {
    /// Second-level text on a card. The system's secondary grey is too light to read on frosted glass.
    static var quiet: Color { .white.opacity(0.88) }
    /// Errors and actions that cannot be undone: the system's red is too light on a light card.
    static var danger: Color { Color(hex: 0xffe1dd) }
}

struct LoadingView: View {
    var body: some View {
        ProgressView()
            .tint(.white)
            .accessibilityLabel(Text(.shellLoading))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 40)
            .listRowBackground(Color.clear)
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
            if let value { Text(value).font(.subheadline).monospacedDigit().foregroundStyle(.quiet).layoutPriority(1) }
        }
        .wholeHeight()
        .accessibilityElement(children: .combine)
    }
}

/// The place in a ranking, before the name. Two figures fit, and the names line up.
struct Rank: View {
    let text: String

    var body: some View {
        Text(verbatim: text).font(.headline).monospacedDigit().foregroundStyle(.quiet).frame(minWidth: 28, alignment: .leading)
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

extension View {
    /// A row's content on a whole number of points: on a fraction, a hairline of court shows between two frosted rows.
    func wholeHeight() -> some View { WholeHeight { self } }

    /// A row that sits on the court itself, without a card: a button from edge to edge, or a note with the margins of a row.
    func onCourtRow(margin: CGFloat = 0) -> some View {
        listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 0, leading: margin, bottom: 0, trailing: margin))
            .listRowSeparator(.hidden)
    }

    /// Small text on the court: white, as the second-level white is too dark there.
    func courtNote() -> some View { font(.footnote).courtText().onCourtRow(margin: Space.card) }
}

private struct WholeHeight: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let size = subviews[0].sizeThatFits(proposal)
        return CGSize(width: size.width, height: size.height.rounded(.up))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

extension View {
    /// A segmented control; at the accessibility text sizes, where segments no longer fit, a menu.
    @ViewBuilder func segmentedOrMenu(_ typeSize: DynamicTypeSize, current: LocalizedStringResource) -> some View {
        if typeSize.isAccessibilitySize {
            // Not `.pickerStyle(.menu)`: in a list it cuts a name that takes two lines.
            Menu { pickerStyle(.inline) } label: {
                HStack {
                    Text(current).multilineTextAlignment(.leading)
                    Image(systemName: "chevron.up.chevron.down").imageScale(.small)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            pickerStyle(.segmented)
        }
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
    var destructive = false
    /// Said in the button for a moment once it is done, before the sheet closes (a copy); nil closes at once.
    var done: LocalizedStringResource?
    let action: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var finished = false
    /// The height of the content, bars included: the sheet is as tall as that, and the large detent scrolls when it is not enough.
    @State private var height: CGFloat = 340

    var body: some View {
        CourtStack(layer: .sheet) {
            CourtList {
                if let message { Section { Text(message).onCourtRow(margin: Space.card) } }
                Section {
                    VStack(spacing: Space.item) {
                        Button { tap() } label: { Text(finished ? done ?? confirm : confirm) }
                            .buttonStyle(destructive ? .destructive : .primary)
                        Button { dismiss() } label: { Text(.profileCancel) }.buttonStyle(.secondary)
                    }
                    .onCourtRow()
                }
            }
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentSize.height + $0.contentInsets.top } action: { _, new in height = new }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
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

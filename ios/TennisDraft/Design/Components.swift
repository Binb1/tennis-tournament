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
            .padding()
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(color, in: .capsule)
            .opacity(enabled ? configuration.isPressed ? 0.8 : 1 : 0.6)
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: Self { PrimaryButtonStyle() }
    static var destructive: Self { PrimaryButtonStyle(color: .danger) }
}

extension ShapeStyle where Self == Color {
    /// Second-level text on a card. The system's secondary grey is too light to read on frosted glass.
    static var quiet: Color { .white.opacity(0.82) }
    /// Errors and actions that cannot be undone: the system's red is too light on a light card.
    static var danger: Color { Color(hex: 0xffc8c2) }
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
            Button(.shellRetry) { Task { await retry() } }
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
struct RowLabel: View {
    let title: String
    var subtitle: String?
    var value: String?

    var body: some View {
        AdaptiveStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                if let subtitle { Text(subtitle).font(.subheadline).foregroundStyle(.quiet) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let value { Text(value).font(.subheadline).monospacedDigit().foregroundStyle(.quiet) }
        }
        .rowPadding()
        .accessibilityElement(children: .combine)
    }
}

extension View {
    /// Room above and below a row's content, for a whole number of points in all: on a fraction, a hairline of court
    /// shows between two frosted rows.
    func rowPadding() -> some View { WholeHeight { self }.padding(.vertical, 4) }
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
    var spacing: CGFloat?
    @ViewBuilder let content: Content
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: spacing))
            : AnyLayout(HStackLayout(spacing: spacing))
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
        CourtStack(isSheet: true) {
            CourtList {
                if let message { Section { Text(message) } }
                Section {
                    VStack(spacing: 12) {
                        Button { tap() } label: { Text(finished ? done ?? confirm : confirm) }
                            .buttonStyle(destructive ? .destructive : .primary)
                        Button { dismiss() } label: { Text(.profileCancel).foregroundStyle(.white).frame(maxWidth: .infinity, minHeight: 52) }
                            .buttonStyle(.glass)
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
            }
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentSize.height + $0.contentInsets.top + $0.contentInsets.bottom } action: { _, new in height = new }
            .contentMargins(.top, 0, for: .scrollContent)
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

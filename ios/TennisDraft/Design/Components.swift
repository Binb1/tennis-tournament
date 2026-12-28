import SwiftUI

/// The main action of a screen. Shows a spinner while `busy`.
struct PrimaryButton: View {
    let title: LocalizedStringResource
    var busy = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .bold()
                .opacity(busy ? 0 : 1)
                .overlay { if busy { ProgressView() } }
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.glassProminent)
        .controlSize(.extraLarge)
        .disabled(busy)
    }
}

struct LoadingView: View {
    var body: some View {
        ProgressView(.shellLoading)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 40)
    }
}

/// A screen that could not load, with a retry.
struct ErrorView: View {
    let message: String
    var retry: (() async -> Void)?

    var body: some View {
        ContentUnavailableView {
            Label(message, systemImage: "exclamationmark.triangle")
        } actions: {
            if let retry { Button(.shellRetry) { Task { await retry() } }.buttonStyle(.glass) }
        }
    }
}

struct SignOutButton: View {
    @Environment(Session.self) private var session

    var body: some View {
        Button(.authSignOut, role: .destructive) { Task { await session.signOut() } }
    }
}

/// Small coloured label: a status, my state.
struct Tag: View {
    let text: String
    var color: Color = .secondary

    var body: some View {
        Text(text)
            .font(.caption.bold())
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(color.opacity(0.15), in: .capsule)
    }
}

/// Items side by side, wrapping onto the next line when they do not fit.
struct Flow: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(proposal.width ?? .infinity, subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let spots = arrange(bounds.width, subviews).origins
        for (view, origin) in zip(subviews, spots) {
            view.place(at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y), proposal: .unspecified)
        }
    }

    private func arrange(_ width: CGFloat, _ subviews: Subviews) -> (size: CGSize, origins: [CGPoint]) {
        var origins: [CGPoint] = []
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            origins.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return (CGSize(width: widest, height: y + rowHeight), origins)
    }
}

extension View {
    /// A segmented control; at the accessibility text sizes, where segments no longer fit, a menu.
    @ViewBuilder func segmentedOrMenu(_ typeSize: DynamicTypeSize) -> some View {
        if typeSize.isAccessibilitySize { pickerStyle(.menu) } else { pickerStyle(.segmented) }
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
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: spacing))
        layout { content }
    }
}

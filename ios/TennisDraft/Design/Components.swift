import SwiftUI

/// A page: scrolling content on the court.
struct CourtPage<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.theme) private var theme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)
                .padding(.vertical, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .background { CourtBackground() }
        .foregroundStyle(theme.chalk)
    }
}

/// Page title in the court's face, with a small label above and the net below.
struct PageTitle: View {
    var eyebrow: LocalizedStringResource?
    let title: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let eyebrow { Text(eyebrow).microLabel() }
            Text(title)
                .displayFont(36)
                .accessibilityAddTraits(.isHeader)
            Net().padding(.top, 8)
        }
    }
}

/// "Tennis Draft" with its ball, for the top bar.
struct Wordmark: View {
    var body: some View {
        HStack(spacing: 8) {
            Image(.ballMark).resizable().frame(width: 20, height: 20).accessibilityHidden(true)
            Text(verbatim: "Tennis Draft").font(Theme.brand(20)).fixedSize()
        }
        .accessibilityElement(children: .combine)
    }
}

/// The main action of a screen. Shows a spinner while `busy`.
struct PrimaryButton: View {
    let title: LocalizedStringResource
    var busy = false
    let action: () -> Void
    @Environment(\.theme) private var theme

    var body: some View {
        Button(action: action) {
            Text(title)
                .bold()
                .foregroundStyle(theme.buttonInk)
                .opacity(busy ? 0 : 1)
                .overlay { if busy { ProgressView().tint(theme.buttonInk) } }
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.glassProminent)
        .controlSize(.extraLarge)
        .tint(theme.chalk)
        .disabled(busy)
    }
}

/// A labelled field, chalk-outlined like the court. Put a TextField or a SecureField in it.
struct CourtField<Input: View>: View {
    let label: LocalizedStringResource
    var hint: LocalizedStringResource?
    @ViewBuilder let input: Input
    @FocusState private var focused: Bool
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label).microLabel().accessibilityHidden(true)
            input
                .focused($focused)
                .padding(.horizontal, 12)
                .frame(minHeight: 48)
                .background(theme.brick.opacity(focused ? 0.5 : 0.3))
                .border(theme.chalk.opacity(0.9), width: 2)
                // The whole box opens the keyboard, not only the line of text.
                .contentShape(.rect)
                .onTapGesture { focused = true }
            if let hint { Text(hint).font(.caption).opacity(0.8) }
        }
    }
}

/// A password field with a show / hide button.
struct PasswordField: View {
    let label: LocalizedStringResource
    var hint: LocalizedStringResource?
    @Binding var password: String
    @State private var visible = false

    var body: some View {
        CourtField(label: label, hint: hint) {
            HStack {
                Group {
                    if visible {
                        TextField(label, text: $password, prompt: Text(verbatim: ""))
                    } else {
                        SecureField(label, text: $password, prompt: Text(verbatim: ""))
                    }
                }
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                Button(visible ? .shellHidePassword : .shellShowPassword, systemImage: visible ? "eye.slash" : "eye") {
                    visible.toggle()
                }
                .labelStyle(.iconOnly)
                .frame(minWidth: 44, minHeight: 44)
            }
        }
    }
}

struct LoadingView: View {
    @Environment(\.theme) private var theme

    var body: some View {
        ProgressView(.shellLoading)
            .tint(theme.chalk)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 40)
    }
}

/// An error inside a page, with an optional retry.
struct ErrorBanner: View {
    let message: String
    var retry: (() async -> Void)?
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(message).frame(maxWidth: .infinity, alignment: .leading)
            if let retry {
                Button(.shellRetry) { Task { await retry() } }.bold().underline()
            }
        }
        .font(.subheadline)
        .padding()
        .background(theme.brick.opacity(0.6))
        .overlay(alignment: .leading) { theme.chalk.frame(width: 4) }
    }
}

extension View {
    /// Titles, in the court's face (some courts set them in capitals).
    func displayFont(_ size: CGFloat, relativeTo style: Font.TextStyle = .largeTitle) -> some View {
        modifier(DisplayFont(size: size, style: style))
    }

    /// Content card: a court box, outlined in chalk.
    func card() -> some View { modifier(Card()) }

    /// The brand in the top bar, on the first screen of a tab.
    func wordmarkBar() -> some View {
        navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Wordmark() }
                    .sharedBackgroundVisibility(.hidden)
            }
    }

    /// Small wide capitals: labels above titles and fields.
    func microLabel() -> some View {
        font(.caption.bold().width(.condensed)).tracking(2.5).textCase(.uppercase).opacity(0.85)
    }
}

private struct DisplayFont: ViewModifier {
    let size: CGFloat
    let style: Font.TextStyle
    @Environment(\.theme) private var theme

    func body(content: Content) -> some View {
        content
            .font(.custom(theme.displayFace, size: size, relativeTo: style))
            .textCase(theme.uppercase ? .uppercase : nil)
    }
}

private struct Card: ViewModifier {
    @Environment(\.theme) private var theme

    func body(content: Content) -> some View {
        content
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.ink.opacity(0.15))
            .border(theme.chalk.opacity(0.9), width: 2)
    }
}

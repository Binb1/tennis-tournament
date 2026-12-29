import SwiftUI

/// The sizes every screen shares, in points.
enum Space {
    /// The screen's margin, the inside of a card, and between two cards.
    static let card: CGFloat = 16
    /// Between a section's title and its card.
    static let header: CGFloat = 10
    /// Above and below the content of a row.
    static let row: CGFloat = 12
    /// Between the items of a row.
    static let item: CGFloat = 12
    /// Between a title and the line under it.
    static let line: CGFloat = 2
    /// The corners of every card.
    static let corner: CGFloat = 22
}

extension Shape where Self == RoundedRectangle {
    static var card: Self { RoundedRectangle(cornerRadius: Space.corner, style: .continuous) }
}

// MARK: - Panes and chips

extension View {
    /// A pane of frosted glass behind this: a real blur of what is under it, a breath of the court's colour, a hairline edge.
    func pane(_ shape: some Shape = .card) -> some View { modifier(PaneModifier(shape: shape)) }

    /// The hairline of light around a pane or a print.
    func glassEdge(_ shape: some Shape = .card) -> some View { modifier(GlassEdge(shape: shape)) }

    /// A status in a small frosted capsule. `tint` fills it: the accent, for what is live or to do.
    func chip(tint: Color? = nil) -> some View { modifier(ChipModifier(tint: tint)) }
}

private struct PaneModifier<S: Shape>: ViewModifier {
    let shape: S
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        content
            .clipShape(shape) // the wash of a pressed row
            .background {
                if opaque {
                    shape.fill(theme.canvas(scheme).mix(with: .white, by: 0.1))
                } else {
                    ZStack {
                        shape.fill(.ultraThinMaterial)
                        shape.fill(.white.opacity(0.05))
                        if contrast == .increased { shape.fill(.black.opacity(0.4)) }
                    }
                    .environment(\.colorScheme, .dark)
                    .overlay(shape.fill(theme.court(scheme).opacity(0.35)).blendMode(.color))
                }
            }
            .glassEdge(shape)
    }
}

private struct GlassEdge<S: Shape>: ViewModifier {
    let shape: S
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        content.overlay {
            shape.stroke(.white.opacity(contrast == .increased ? 0.7 : 0.27), lineWidth: 4 / 3).clipShape(shape).allowsHitTesting(false)
        }
    }
}

private struct ChipModifier: ViewModifier {
    let tint: Color?
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var typeSize

    func body(content: Content) -> some View {
        content
            .font(.subheadline.weight(.semibold))
            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
            .foregroundStyle(tint == nil ? .white : .ballInk)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background {
                if let tint {
                    Capsule().fill(tint)
                } else {
                    Capsule().fill(.ultraThinMaterial)
                    Capsule().fill(contrast == .increased ? .black.opacity(0.5) : .white.opacity(0.12))
                }
            }
            .overlay { Capsule().strokeBorder(.white.opacity(0.22), lineWidth: 0.75) }
    }
}

// MARK: - Buttons

/// A capsule of Liquid Glass: the accent for the main action of a screen, clear for the others.
struct GlassButtonStyle: ButtonStyle {
    var tint: Color?
    var ink = Color.white
    /// From edge to edge, or as wide as its words when it floats over the page.
    var wide = true
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(ink)
            .multilineTextAlignment(.center)
            .padding(.horizontal, wide ? Space.card : 26)
            .padding(.vertical, 8)
            .frame(maxWidth: wide ? .infinity : nil, minHeight: 52)
            .contentShape(.capsule)
            .glassEffect(.regular.tint(tint).interactive(enabled), in: .capsule)
            .opacity(enabled ? 1 : 0.55)
    }
}

/// A card that springs down a little under the finger.
struct PressableStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(.snappy(duration: 0.22, extraBounce: 0.08), value: configuration.isPressed)
    }
}

/// A row of a pane: a wash over the whole row under the finger, on at once, fading out.
struct RowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                Rectangle().fill(.white.opacity(configuration.isPressed ? 0.1 : 0))
                    .padding(.horizontal, -Space.card).padding(.vertical, -Space.row)
            }
            .contentShape(Rectangle().inset(by: -Space.row))
            .animation(configuration.isPressed ? nil : .smooth(duration: 0.25), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == GlassButtonStyle {
    static var primary: Self { GlassButtonStyle(tint: .ball, ink: .ballInk) }
    static var secondary: Self { GlassButtonStyle() }
    static var destructive: Self { GlassButtonStyle(tint: Color(hex: 0xb3261e)) }
    /// The next thing to do, over the page: give it to `safeAreaInset(edge: .bottom)`.
    static var floating: Self { GlassButtonStyle(tint: .ball, ink: .ballInk, wide: false) }
}

extension ButtonStyle where Self == PressableStyle {
    static var pressable: Self { PressableStyle() }
}

/// The main action of a screen. Shows a spinner while `busy`.
struct PrimaryButton: View {
    let title: LocalizedStringResource
    var busy = false
    var style = GlassButtonStyle.primary
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .opacity(busy ? 0 : 1)
                .overlay { if busy { ProgressView().tint(.ballInk) } }
        }
        .buttonStyle(style)
        .disabled(busy)
    }
}

// MARK: - Tabs

/// The tabs of a page as plain text on the court: the selected one is bold, the others step back.
struct TextTabs<Tab: Hashable>: View {
    let tabs: [(tab: Tab, title: LocalizedStringResource)]
    @Binding var selection: Tab

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 20) {
                    ForEach(tabs, id: \.tab) { tab, title in
                        let selected = tab == selection
                        Button { withAnimation(.snappy) { selection = tab } } label: {
                            Text(title)
                                .font(.text(18, relativeTo: .title3).weight(selected ? .bold : .medium))
                                .foregroundStyle(selected ? .white : .quiet)
                                .padding(.vertical, 8)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 20)
            }
            .scrollIndicators(.hidden)
            .onChange(of: selection) { withAnimation(.snappy) { proxy.scrollTo(selection, anchor: .center) } }
        }
        .padding(.horizontal, -Space.card) // out to the edges of the screen
        .sensoryFeedback(.selection, trigger: selection)
    }
}

// MARK: - Motion

extension Animation {
    /// Content that arrives.
    static let arrive = Animation.smooth(duration: 0.3)
}

extension AnyTransition {
    /// Content fades in and rises a little; what it replaces leaves at once.
    static var arrive: AnyTransition { .asymmetric(insertion: AnyTransition(Arrive()), removal: .identity) }
}

private struct Arrive: Transition {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .opacity(phase.isIdentity ? 1 : 0)
            .offset(y: phase == .willAppear && !reduceMotion ? 10 : 0)
    }
}

extension View {
    /// Figures that roll when they change: a countdown, a rank, points.
    func rolling(_ value: some Equatable, down: Bool = false) -> some View {
        modifier(Rolling(value: value, down: down))
    }

    /// Breathes softly between full and faint: something live, or still on its way. Still under Reduce Motion.
    func breathing(to faint: Double = 0.45, _ duration: Double = 0.9) -> some View { modifier(Breathing(faint: faint, duration: duration)) }

    /// A card that is live: its edge lights up and fades, slowly.
    @ViewBuilder func livePulse(_ live: Bool) -> some View {
        if live {
            overlay { RoundedRectangle.card.strokeBorder(.ball, lineWidth: 1.5).breathing(to: 0.15, 2.4).allowsHitTesting(false).accessibilityHidden(true) }
        } else {
            self
        }
    }
}

private struct Rolling<Value: Equatable>: ViewModifier {
    let value: Value
    let down: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.monospacedDigit()
            .contentTransition(reduceMotion ? .opacity : .numericText(countsDown: down))
            .animation(.snappy, value: value)
    }
}

private struct Breathing: ViewModifier {
    let faint: Double
    let duration: Double
    @State private var out = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            // Only the opacity rides the endless animation, never a change of layout.
            .animation(reduceMotion ? nil : .easeInOut(duration: duration).repeatForever(autoreverses: true)) { $0.opacity(out ? faint : 1) }
            .onAppear { out = !reduceMotion }
            .onDisappear { out = false }
    }
}

/// The breathing dot of what is being played.
struct LiveDot: View {
    @ScaledMetric(relativeTo: .subheadline) private var size = 7

    var body: some View {
        Circle().fill(.ball).frame(width: size, height: size).breathing().accessibilityHidden(true)
    }
}

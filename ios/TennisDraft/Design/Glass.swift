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
    /// The ground of a card behind this (`CardSurface`). Not `raised`, it has no shadow: for a ranking, as high as a thousand rows.
    func pane(_ shape: some InsettableShape = .card, raised: Bool = true) -> some View {
        clipShape(shape) // the wash of a pressed row
            .background { CardSurface(shape: shape, raised: raised) }
    }

    /// The hairline of light around a print or a flag.
    func glassEdge(_ shape: some Shape = .card) -> some View { modifier(GlassEdge(shape: shape)) }

    /// A status in a small dark capsule. `tint` fills it: the accent, for what is to do.
    func chip(tint: Color? = nil) -> some View { modifier(ChipModifier(tint: tint)) }
}

private struct GlassEdge<S: Shape>: ViewModifier {
    let shape: S
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        content.overlay {
            shape.stroke(.white.opacity(contrast == .increased ? 0.7 : 0.22), lineWidth: 1.25).clipShape(shape).allowsHitTesting(false)
        }
    }
}

private struct ChipModifier: ViewModifier {
    let tint: Color?
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var typeSize

    func body(content: Content) -> some View {
        // On several lines, the ends of a capsule would cut the words.
        let shape = RoundedRectangle(cornerRadius: typeSize.isAccessibilitySize ? 18 : 40, style: .continuous)
        content
            .font(.subheadline.weight(.semibold))
            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
            .foregroundStyle(tint == nil ? .white : .ballInk)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background { shape.fill(tint ?? .black.opacity(contrast == .increased ? 0.6 : 0.3)) } // what is under it, deeper: 4.5:1 on every court
            .overlay { shape.strokeBorder(.white.opacity(0.18), lineWidth: 0.75) }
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
            .animation(.press, value: configuration.isPressed)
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
            .animation(configuration.isPressed ? nil : .arrive, value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == GlassButtonStyle {
    static var primary: Self { GlassButtonStyle(tint: .ball, ink: .ballInk) }
    static var secondary: Self { GlassButtonStyle() }
    static var destructive: Self { GlassButtonStyle(tint: Color(hex: 0xb3261e)) }
    /// The next thing to do, over the page: give it to `safeAreaBar(edge: .bottom)`.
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

/// The tabs of a page as plain text on the court. The selected one is on glass, which slides from one to the other.
struct TextTabs<Tab: Hashable>: View {
    let tabs: [(tab: Tab, title: LocalizedStringResource)]
    @Binding var selection: Tab
    @Namespace private var glass
    @Environment(\.pageScroll) private var page

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 0) {
                    ForEach(tabs, id: \.tab) { tab, title in
                        let selected = tab == selection
                        Button { withAnimation(.move) { selection = tab } } label: {
                            Text(title)
                                .font(.text(17, relativeTo: .title3).weight(.semibold))
                                .foregroundStyle(selected ? .white : .quiet)
                                .padding(.horizontal, 14).padding(.vertical, 7)
                                .background { if selected { Color.clear.glassEffect(.regular, in: .capsule).matchedGeometryEffect(id: "selected", in: glass) } }
                                .contentShape(.capsule)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                .padding(.horizontal, Space.card)
            }
            .scrollIndicators(.hidden)
            .onChange(of: selection) {
                withAnimation(.move) { proxy.scrollTo(selection, anchor: .center) }
                page?.showContent()
            }
        }
        .padding(.horizontal, -Space.card) // out to the edges of the screen
        .sensoryFeedback(.selection, trigger: selection)
    }
}

// MARK: - Motion

extension View {
    /// The button a sheet grows out of, and goes back into.
    func growsInto(_ sheet: some Hashable, _ zoom: Namespace.ID) -> some View { matchedTransitionSource(id: sheet, in: zoom) }
    func grows(from button: some Hashable, _ zoom: Namespace.ID) -> some View { navigationTransition(.zoom(sourceID: button, in: zoom)) }
}

/// The three movements of the app. (Alone apart: the opening, and the lights and the waves of the stadiums.)
extension Animation {
    /// Content that arrives, changes or leaves.
    static let arrive = Animation.smooth(duration: 0.3)
    /// What a tap sends somewhere: a selection, a disclosure, a scroll.
    static let move = Animation.snappy
    /// Under the finger.
    static let press = Animation.snappy(duration: 0.2)
}

extension AnyTransition {
    /// Content fades in and rises a little, over what it replaces, which fades out in its place.
    static var arrive: AnyTransition { AnyTransition(Arrive()) }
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
}

private struct Rolling<Value: Equatable>: ViewModifier {
    let value: Value
    let down: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.monospacedDigit()
            .contentTransition(reduceMotion ? .opacity : .numericText(countsDown: down))
            .animation(.move, value: value)
    }
}

private struct Breathing: ViewModifier {
    let faint: Double
    let duration: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        // One breath after the other: an animation that repeats for ever would go on once the view has gone.
        // Only the light: the size, which may still be settling as the view comes, does not take the animation.
        content.phaseAnimator(reduceMotion ? [1] : [1, faint]) { view, light in
            view.transaction { $0.animation = nil }.opacity(light)
        } animation: { _ in .easeInOut(duration: duration) }
    }
}

/// The breathing dot of what is being played.
struct LiveDot: View {
    var color = Color.white
    @ScaledMetric(relativeTo: .subheadline) private var size = 7

    var body: some View {
        Circle().fill(color).frame(width: size, height: size).breathing().accessibilityHidden(true)
    }
}

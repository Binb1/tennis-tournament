import SwiftUI

/// A tournament to open, and the card it opens from: its stadium flies from there to the top of the page.
struct OpenedTournament: Hashable {
    let tournament: Tournament
    /// nil: from a row or a link.
    var card: ArenaPlace.Size?
    /// nil: not known here.
    var mood: ArenaMood?
}

/// A card that opens its tournament's page by growing into it.
struct CardLink<Card: View>: View {
    let opened: OpenedTournament
    let zoom: Namespace.ID
    @ViewBuilder let card: Card

    var body: some View {
        NavigationLink(value: opened) { card }
            .buttonStyle(CardPressStyle())
            // Not cut to the card: the stadium goes over its edge.
            .matchedTransitionSource(id: opened.tournament.id, in: zoom)
    }
}

extension View {
    /// Opens the page of the `CardLink`s of a stack.
    func opensTournaments(userID: UUID, zoom: Namespace.ID) -> some View {
        navigationDestination(for: OpenedTournament.self) { opened in
            TournamentView(opened: opened, userID: userID).navigationTransition(.zoom(sourceID: opened.tournament.id, in: zoom))
        }
    }
}

// MARK: - The top of a tournament's page

extension EnvironmentValues {
    /// The arena at the top of a tournament's page.
    @Entry var pageArena: ArenaScene?
}

struct ArenaScene: Equatable {
    let place: ArenaPlace
    /// Where it was in the card.
    let card: ArenaPlace?
    let mood: ArenaMood

    init(_ opened: OpenedTournament) {
        let tournament = opened.tournament
        place = .page(tournament)
        card = opened.card.map { size in
            var place = ArenaPlace.of(tournament, size)
            place.y += place.over
            return place
        }
        mood = opened.mood ?? ArenaMood(full: tournament.status == .live, dark: tournament.status == .finished)
    }

    /// The height of the bars it is made for, and how much wider than a card the page is.
    static let bars = 106.0, grow = 1.087
    /// How far under the bars the title starts: just under the arena.
    var titleTop: CGFloat { max(34, (place.y + place.reach.height) * Self.grow - Self.bars) }
}

/// The card again, as wide as the screen: its colour down to the wall, and its arena.
struct ArenaHeader: View {
    let scene: ArenaScene
    /// The height of the bars.
    let bar: CGFloat
    /// Where the wall is, at the right edge of the screen.
    let wall: CGFloat
    /// It starts where it was in the card, and comes to its place while the page opens.
    @State private var landed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.theme) private var theme
    @Environment(\.cardScheme) private var scheme

    var body: some View {
        GeometryReader { page in
            let width = page.size.width, fall = width * tan(14 * .pi / 180), grow = width / (width - 2 * Space.card)
            var place = scene.place
            if bar > 0 { place.y += (bar - ArenaScene.bars) / grow }
            return ZStack(alignment: .topLeading) {
                if CourtArt.page == nil {
                    theme.wall(scheme).clipShape(Ground(wall: wall + 36, fall: fall))
                    theme.ground(scheme).clipShape(Ground(wall: wall, fall: fall))
                }
                ArenaView(place: place, from: landed || reduceMotion ? nil : scene.card, full: scene.mood.full)
                    .frame(width: width - 2 * Space.card, height: 300)
                    .scaleEffect(grow, anchor: .topLeading)
            }
            .colorMultiply(Color(white: scene.mood.dark ? 0.58 : 1))
            .onAppear { land() }
            // On the way back it goes to its card first: there is only one of it while the page fades.
            .background { Leaving(leaves: leave, stays: land) }
        }
    }

    /// At once: the card is already coming in over it.
    private func leave() {
        var now = Transaction(animation: nil)
        now.disablesAnimations = true
        UIView.performWithoutAnimation { withTransaction(now) { landed = false } }
    }

    private func land() { withAnimation(.spring(duration: 0.7, bounce: 0.12)) { landed = true } }

    private nonisolated struct Ground: Shape {
        let wall, fall: Double

        func path(in rect: CGRect) -> Path {
            Path { path in
                path.addLines([CGPoint(x: 0, y: 0), CGPoint(x: rect.maxX, y: 0), CGPoint(x: rect.maxX, y: wall), CGPoint(x: 0, y: wall + fall)])
                path.closeSubpath()
            }
        }
    }
}

/// Tells when the page closes, by its button or once the finger lets it go, and when it stays after all.
private struct Leaving: UIViewControllerRepresentable {
    let leaves: () -> Void
    let stays: () -> Void

    func makeUIViewController(context: Context) -> Controller { Controller() }
    func updateUIViewController(_ controller: Controller, context: Context) { (controller.leaves, controller.stays) = (leaves, stays) }

    final class Controller: UIViewController {
        var leaves = {}, stays = {}
        private var left = false

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            // Another tab or a page over this one is not leaving.
            let page = sequence(first: self as UIViewController, next: \.parent).first { $0.parent is UINavigationController }
            guard !left, let page, (page.parent as? UINavigationController)?.viewControllers.contains(page) == false else { return }
            // Under the finger, the page stays whole until it is let go.
            if let swipe = page.transitionCoordinator, swipe.isInteractive {
                swipe.notifyWhenInteractionChanges { [weak self] in if !$0.isCancelled { self?.leave() } }
            } else {
                leave()
            }
        }

        private func leave() {
            left = true
            leaves()
        }

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            if left { (left, _) = (false, stays()) }
        }
    }
}

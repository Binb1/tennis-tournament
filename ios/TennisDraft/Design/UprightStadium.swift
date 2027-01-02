import SwiftUI

/// The stadium of the opening and of the welcome screen: seen from straight above, its court upright, its crowd jumping up as on the
/// website's home page (Crowd.metal). One for each Grand Slam, which the other courts share; ios/scripts/opening.py makes the pictures.
struct UprightStadium: View {
    /// Time that only passes while the stadium is drawn, from its first frame: a stall delays the crowd, it does not skip it.
    final class Clock {
        private(set) var now = 0.0
        private var last: Date?
        /// When everyone jumps up.
        fileprivate var cheer: Double?

        fileprivate func tick(_ date: Date) -> Double {
            if let last { now += min(1 / 15, max(0, date.timeIntervalSince(last))) }
            last = date
            return now
        }
    }

    let court: Theme.ID
    /// The same one for the opening and the screen it leads to: the crowd goes on.
    let clock: Clock
    /// Nobody moves.
    var still = false
    /// Out of sight.
    var paused = false
    @State private var picture: UIImage?
    @State private var crowd: UIImage?

    /// The name of its pictures, and their shape: as opening.py says.
    static func file(_ court: Theme.ID) -> (name: String, shape: CGSize) {
        switch (court, court.surface) {
        case (_, .clay): ("opening-clay", CGSize(width: 1320, height: 1750))
        case (_, .grass): ("opening-wimbledon", CGSize(width: 1320, height: 1666))
        case (.usopen, _), (.canada, _), (.cincinnati, _): ("opening-usopen", CGSize(width: 1320, height: 2188))
        default: ("opening-ao", CGSize(width: 1320, height: 1399))
        }
    }

    var body: some View {
        let (name, shape) = Self.file(court), image = UprightPictures.ready(name) ?? picture
        ZStack {
            if let image {
                TimelineView(.animation(paused: still || paused)) { frame in
                    let now = clock.tick(frame.date)
                    Image(uiImage: image).resizable().visualEffect { [crowd, cheer = clock.cheer] stadium, box in
                        stadium.colorEffect(Self.shader(crowd, box.size, at: now - (cheer ?? now)), isEnabled: crowd != nil)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .aspectRatio(shape, contentMode: .fit)
        .task(id: name) { picture = await UprightPictures.picture(name) }
        .task(id: still ? nil : name) {
            guard !still, let image = await UprightPictures.crowd(name) else { crowd = nil; return }
            try? await Self.shader(image, CGSize(width: 1, height: 1), at: 0).compile(as: .colorEffect) // or the first frame waits for it
            if clock.cheer == nil { clock.cheer = max(0.4, clock.now) }
            crowd = image
        }
        .accessibilityHidden(true)
    }

    private nonisolated static func shader(_ crowd: UIImage?, _ size: CGSize, at time: Double) -> Shader {
        ShaderLibrary.cheering(.image(Image(uiImage: crowd ?? UIImage())), .float2(size), .float(time))
    }
}

/// Its pictures. Asked for as the app starts, they are there at the first frame; they are large, and not kept once the opening has left.
enum UprightPictures {
    private static var kept: [String: UIImage] = [:]
    private static var reads: [String: Task<UIImage?, Never>] = [:]

    static func prepare(_ court: Theme.ID) {
        let name = UprightStadium.file(court).name
        _ = (read(name, makePicture), read(name + "-up", makeCrowd))
    }

    static func forget() { kept = [:] }

    static func ready(_ name: String) -> UIImage? { kept[name] }
    @discardableResult static func picture(_ name: String) async -> UIImage? { await image(name, makePicture) }
    static func crowd(_ name: String) async -> UIImage? { await image(name + "-up", makeCrowd) }

    private static func image(_ name: String, _ make: @escaping @Sendable (String) -> UIImage?) async -> UIImage? {
        if let image = kept[name] { return image }
        let image = await read(name, make).value
        (kept[name], reads[name]) = (image, nil)
        return image
    }

    private static func read(_ name: String, _ make: @escaping @Sendable (String) -> UIImage?) -> Task<UIImage?, Never> {
        let read = reads[name] ?? Task.detached(priority: .userInitiated) { make(name) }
        reads[name] = read
        return read
    }

    private nonisolated static func makePicture(_ name: String) -> UIImage? { ArenaFiles.image(name).flatMap { UIImage(cgImage: $0).preparingForDisplay() } }

    private nonisolated static func makeCrowd(_ name: String) -> UIImage? {
        guard let standing = ArenaFiles.image(name), let map = ArenaFiles.image(name.replacing("-up", with: "-map")) else { return nil }
        return ArenaFiles.crowd(standing: standing, map: map).map { UIImage(cgImage: $0) }
    }
}

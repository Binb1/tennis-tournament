import SwiftUI

/// The website's pixel animations for a pick's result (src/components/pixel): a win, the player jumps and balls fly; a
/// loss, the ball clips the net and drops. Played once per result on this device, then it rests on its last frame.
struct PixelResult: View {
    enum Kind: String { case won, lost }

    let kind: Kind
    /// The pick this result is for: it plays once for each. Without one it plays as it appears, without a haptic (`TryIt`).
    let id: String?
    @State private var started: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    private var scene: Moment { kind == .won ? .win : .net }
    private var seenKey: String? { id.map { "pixel.\(kind.rawValue).\($0)" } }

    var body: some View {
        // Paused (no timer at all) while nothing moves.
        TimelineView(.animation(paused: started == nil)) { context in
            let time = started.map { context.date.timeIntervalSince($0) } ?? .infinity
            Canvas { canvas, _ in scene.draw(&canvas, time: time) }.drawingGroup() // without it, the zoom of the page freezes while it appears
        }
        .frame(width: CGFloat(scene.width * Moment.unit), height: CGFloat(scene.height * Moment.unit))
        .accessibilityHidden(true) // the text beside it says the same
        .sensoryFeedback(trigger: started) { _, new in id == nil || new == nil ? nil : kind == .won ? .success : .warning }
        .task(id: scenePhase) {
            guard scenePhase == .active, !reduceMotion, seenKey.map({ !UserDefaults.standard.bool(forKey: $0) }) ?? true else { return }
            // Once the page has come: played on the way, it makes the movement of the page stutter.
            try? await Task.sleep(for: .seconds(id == nil ? 0.1 : 0.7))
            if Task.isCancelled { return }
            started = .now
            // Played when it has run to its end: leaving the screen before shows it again.
            try? await Task.sleep(for: .seconds(scene.duration))
            if Task.isCancelled { return }
            if let seenKey { UserDefaults.standard.set(true, forKey: seenKey) }
            started = nil
        }
    }
}

// MARK: - The scenes

private extension PixelResult {
    /// A scene is drawn from the time since it started: `.infinity` is its last frame.
    struct Moment {
        /// Points per pixel: a whole number, so the pixels stay sharp.
        static let unit = 2
        let width: Int
        let height: Int
        let duration: Double
        let render: (inout GraphicsContext, Double) -> Void

        func draw(_ canvas: inout GraphicsContext, time: Double) { render(&canvas, time) }

        /// The player cheers, jumping four times, while ten balls burst from his racket.
        static let win = Moment(width: 40, height: 30, duration: 1.6) { canvas, time in
            canvas.rect(6, 28, 28, 1, .chalk, opacity: 0.8)
            let steps = [0, -2, -3, -2] // the jump, in four frames
            let jump = time < 1.6 ? steps[Int(time / 0.1) % 4] : 0
            canvas.sprite(Sprites.cheer, x: 12, y: 14 + jump)
            for (i, ball) in confetti.enumerated() where time < 2.6 {
                let t = (time - ball.delay) / 1.3
                guard t >= 0, t < 1 else { continue }
                // Out and up, then falling and fading.
                let out = min(t / 0.55, 1), fall = max((t - 0.55) / 0.45, 0)
                let eased = 1 - (1 - out) * (1 - out)
                let size = i % 3 == 0 ? 2 : 1
                canvas.rect(
                    19 + Int((ball.dx * eased).rounded()), 20 + Int((ball.dy * eased + 16 * fall * fall).rounded()), size, size,
                    ball.chalk ? .chalk : .ball, opacity: 1 - fall
                )
            }
        }

        /// The ball clips the net tape, the net shakes, the ball drops on this side.
        static let net = Moment(width: 50, height: 32, duration: 1.6) { canvas, time in
            let t = min(time / 1.6, 1)
            canvas.rect(0, 30, 50, 1, .chalk, opacity: 0.8)
            canvas.rect(27, 13, 1, 17, .chalk)
            let shake = switch t {
            case ..<0.46: 0
            case ..<0.52: 2
            case ..<0.58: -1
            case ..<0.64: 1
            default: 0
            }
            for i in 0..<8 { canvas.rect(28, 15 + i * 2 + shake, 1, 1, .chalk, opacity: 0.5) }
            canvas.rect(25, 13 + shake, 5, 1, .chalk)
            let (dx, dy) = ballPath(at: (t * 15).rounded(.down) / 15) // 15 frames a second
            canvas.sprite(Sprites.ball, x: 2 + dx, y: 4 + dy)
        }

        private static let path: [(t: Double, x: Double, y: Double)] = [
            (0, 0, 0), (0.45, 22, 8), (0.52, 20, 9), (0.75, 19, 22), (0.84, 17, 19), (0.92, 15, 22), (1, 14, 22),
        ]

        private static func ballPath(at t: Double) -> (Int, Int) {
            let i = path.lastIndex { $0.t <= t } ?? 0, a = path[i], b = path[min(i + 1, path.count - 1)]
            let f = b.t > a.t ? (t - a.t) / (b.t - a.t) : 0
            return (Int((a.x + (b.x - a.x) * f).rounded()), Int((a.y + (b.y - a.y) * f).rounded()))
        }

        private static let confetti: [(dx: Double, dy: Double, chalk: Bool, delay: Double)] = [
            (-14, -12, false, 0), (-9, -18, true, 0.05), (-3, -20, false, 0.1), (4, -19, true, 0), (10, -16, false, 0.08),
            (15, -10, true, 0.03), (-17, -4, true, 0.12), (18, -3, false, 0.12), (-6, -9, false, 0.18), (7, -8, true, 0.2),
        ]
    }
}

// MARK: - Drawing

private extension GraphicsContext {
    mutating func rect(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ color: Sprites.Ink, opacity: Double = 1) {
        let u = CGFloat(PixelResult.Moment.unit)
        fill(Path(CGRect(x: CGFloat(x) * u, y: CGFloat(y) * u, width: CGFloat(w) * u, height: CGFloat(h) * u)),
             with: .color(color.color.opacity(opacity)), style: FillStyle(antialiased: false))
    }

    /// One rectangle for each run of a colour in a row.
    mutating func sprite(_ rows: [String], x: Int, y: Int) {
        for (j, row) in rows.enumerated() {
            let cells = Array(row)
            var i = 0
            while i < cells.count {
                var n = 1
                while i + n < cells.count, cells[i + n] == cells[i] { n += 1 }
                if let ink = Sprites.Ink(rawValue: cells[i]) { rect(x + i, y + j, n, 1, ink) }
                i += n
            }
        }
    }
}

/// One character per pixel, one string per row, "." for nothing: the website's sprites.
private enum Sprites {
    enum Ink: Character {
        case ink = "k", chalk = "c", ball = "b", skin = "s", shirt = "p", shorts = "w"

        var color: Color {
            switch self {
            case .ink: Color(hex: 0x0c1824)
            case .chalk, .shirt: .white
            case .ball: Color(hex: 0xdcec3c)
            case .skin: Color(hex: 0xe2a676)
            case .shorts: Color(hex: 0x0c1824)
            }
        }
    }

    static let cheer = [
        "...........ccc.",
        "..s..kkk..c...c",
        "..s.kkkkk.c...c",
        "..s.ksss...ccc.",
        "...sssss..sc...",
        "...pppppps.....",
        "...pppppp......",
        "...pppppp......",
        "....pppp.......",
        "....ww.ww......",
        "....ww.ww......",
        "....ss.ss......",
        "....ss.ss......",
        "...kkk.kkk.....",
    ]

    static let ball = [".bb.", "bbbb", "bbbb", ".bb."]

    static let ballBoy = [
        [
            "...kkk....", "..kssss...", "...sss....", "..pppp....", ".spppps...", "..pppp....", "..ww.ww...", ".ss...ss..", "kk.....kk.",
        ],
        [
            "...kkk....", "..kssss...", "...sss....", "..pppp....", "..ppppss..", ".spppp....", "...www....", "...ss.....", "...kk.....",
        ],
    ]
}

/// A ball boy running along the lock row in the last hour before a lock, as on the website. Still (so: absent) with
/// Reduce Motion.
struct BallBoyRun: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if !reduceMotion {
            let unit = CGFloat(PixelResult.Moment.unit)
            TimelineView(.animation) { context in
                Canvas { canvas, size in
                    let time = context.date.timeIntervalSinceReferenceDate
                    // Across the row in five seconds, taking a step every 0.3 s.
                    let progress = time.truncatingRemainder(dividingBy: 5) / 5
                    let x = Int(-16 + (size.width / unit + 24) * progress)
                    canvas.sprite(Sprites.ballBoy[Int(time / 0.3) % 2], x: x, y: 0)
                }
            }
            .frame(height: 9 * unit)
            .accessibilityHidden(true)
        }
    }
}

import MetalKit
import SwiftUI

/// The stadium of the welcome screen, where the one of the opening lands: seen from straight above, its court upright, its crowd jumping
/// up, then, every seven seconds, a part of the stands. One for each Grand Slam, which the other courts share.
struct UprightStadium: View {
    /// Time that only passes while the stadium is drawn, from its first frame: a stall delays what happens, it does not skip it.
    final class Clock {
        private(set) var now = 0.0
        private var last: Date?
        /// Time waits here.
        var limit = Double.infinity
        /// When the crowd of the welcome screen jumps up.
        static let cheer = 1.9

        func tick(_ date: Date) -> Double {
            if let last { now = max(now, min(limit, now + min(1 / 15, max(0, date.timeIntervalSince(last))))) }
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
    @State private var stadium: Stadium?
    /// Around the stadium, for its shadow.
    private static let air = 60.0

    var body: some View {
        let plan = StadiumPlan.of(court)
        Color.clear
            .aspectRatio(plan.size.width / plan.size.height, contentMode: .fit)
            .overlay {
                if let stadium = stadium ?? UprightStadiums.ready(court) {
                    TimelineView(.animation(minimumInterval: 1 / 60, paused: still || paused)) { frame in
                        StadiumView(stadium: stadium, shot: .whole(still ? 0 : clock.tick(frame.date), air: Self.air))
                    }
                    .padding(-Self.air)
                }
            }
            .task(id: plan.name) { stadium = await UprightStadiums.stadium(court) }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// What to draw of a stadium.
struct StadiumShot {
    /// From above: how high, for a lens (how far it sees up and down at one metre), the turn, and where the middle goes, from -1 to 1.
    var high = 0.0, lens = 1.0, turn = 0.0, shift = CGPoint.zero
    /// The whole stadium on the page, fitted to the view, which has so much air around; nil: inside it, as far as the eye sees.
    var air: Double?
    var time = 0.0
    /// Since everyone jumps up.
    var cheer = -1.0
    /// From the lines of the court (0) to the frame of the logo (1).
    var logo = 0.0
    /// The lines of the court that are not in the logo.
    var lines = (doubles: 1.0, singles: 1.0)
    /// The logo itself is over it.
    var bare = false
    /// The film: the blur of the speed and of the turn, the glow, the light; and how much of it is left.
    var speed = 0.0, spin = 0.0, glow = 0.5, light = 1.0, opacity = 1.0

    static func whole(_ time: Double, air: Double) -> StadiumShot {
        StadiumShot(air: air, time: time, cheer: time - UprightStadium.Clock.cheer)
    }
}

/// Draws a shot in the same frame as the views around it.
struct StadiumView: UIViewRepresentable {
    let stadium: Stadium
    let shot: StadiumShot

    func makeUIView(context: Context) -> Canvas { Canvas() }
    func updateUIView(_ canvas: Canvas, context: Context) { (canvas.stadium, canvas.shot) = (stadium, shot); canvas.draw() }

    final class Canvas: UIView {
        var stadium: Stadium?
        var shot = StadiumShot()
        private var targets: Stadium.Targets?

        override class var layerClass: AnyClass { CAMetalLayer.self }

        override func layoutSubviews() {
            super.layoutSubviews()
            draw()
        }

        func draw() {
            guard let stadium, let layer = layer as? CAMetalLayer, let window, bounds.width > 0 else { return }
            let scale = window.screen.scale, size = CGSize(width: (bounds.width * scale).rounded(), height: (bounds.height * scale).rounded())
            if layer.device == nil || layer.drawableSize != size {
                layer.device = stadium.kit.device
                layer.pixelFormat = StadiumKit.format
                layer.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
                layer.isOpaque = false
                layer.contentsScale = scale
                layer.drawableSize = size
                layer.presentsWithTransaction = true
                targets = Stadium.Targets(stadium.kit.device, size, film: shot.air == nil)
            }
            guard let targets, let drawable = layer.nextDrawable(), let commands = stadium.kit.queue.makeCommandBuffer() else { return }
            stadium.draw(shot, points: bounds.size, in: targets, to: drawable.texture, commands)
            commands.commit()
            commands.waitUntilScheduled()
            drawable.present()
        }
    }
}

/// The stadiums that are made. Asked for as the app starts, the first one is there at the first frame; it is not kept once the opening
/// has left, but by the welcome screen.
enum UprightStadiums {
    private static var kept: [String: Stadium] = [:]
    private static var making: [String: Task<Stadium?, Never>] = [:]

    static func prepare(_ court: Theme.ID) { _ = make(.of(court)) }
    static func forget() { kept = [:] }
    static func ready(_ court: Theme.ID) -> Stadium? { kept[StadiumPlan.of(court).name] }

    static func stadium(_ court: Theme.ID) async -> Stadium? {
        let plan = StadiumPlan.of(court)
        if let stadium = kept[plan.name] { return stadium }
        let stadium = await make(plan).value
        (kept[plan.name], making[plan.name]) = (stadium, nil)
        return stadium
    }

    private static func make(_ plan: StadiumPlan) -> Task<Stadium?, Never> {
        let task = making[plan.name] ?? Task.detached(priority: .userInitiated) { Stadium(plan) }
        making[plan.name] = task
        return task
    }
}

// MARK: - The drawing

/// What every stadium is drawn with (Stadium.metal).
nonisolated final class StadiumKit: @unchecked Sendable {
    static let format = MTLPixelFormat.bgra8Unorm, samples = 4
    static let shared = StadiumKit()
    let device: MTLDevice, queue: MTLCommandQueue
    let ground, rim, wall, person, flash, film: MTLRenderPipelineState
    /// The people from above: what they are made of, and where they are.
    let parts, cover: MTLTexture

    private init?() {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(), let library = device.makeDefaultLibrary() else { return nil }
        func pipeline(_ vertex: String, _ fragment: String, formats: [MTLPixelFormat] = [StadiumKit.format], samples: Int = StadiumKit.samples) throws -> MTLRenderPipelineState {
            let how = MTLRenderPipelineDescriptor()
            how.vertexFunction = library.makeFunction(name: vertex)
            how.fragmentFunction = library.makeFunction(name: fragment)
            how.rasterSampleCount = samples
            for (place, format) in formats.enumerated() {
                let color = how.colorAttachments[place]!
                color.pixelFormat = format
                guard samples > 1 else { continue }
                color.isBlendingEnabled = true
                (color.sourceRGBBlendFactor, color.sourceAlphaBlendFactor) = (.one, .one)
                (color.destinationRGBBlendFactor, color.destinationAlphaBlendFactor) = (.oneMinusSourceAlpha, .oneMinusSourceAlpha)
            }
            return try device.makeRenderPipelineState(descriptor: how)
        }
        func texture(_ format: MTLPixelFormat) -> MTLTexture? {
            let how = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: 1024, height: 128, mipmapped: true)
            how.usage = [.renderTarget, .shaderRead]
            how.storageMode = .private
            return device.makeTexture(descriptor: how)
        }
        guard let ground = try? pipeline("groundPlace", "groundColor"), let rim = try? pipeline("groundPlace", "rimColor"), let wall = try? pipeline("wallPlace", "wallColor"),
              let person = try? pipeline("personPlace", "personColor"), let flash = try? pipeline("flashPlace", "flashColor"), let film = try? pipeline("filmPlace", "filmColor", samples: 1),
              let sketch = try? pipeline("sketchPlace", "sketchColor", formats: [.rgba8Unorm, .r8Unorm], samples: 1),
              let parts = texture(.rgba8Unorm), let cover = texture(.r8Unorm), let commands = queue.makeCommandBuffer() else { return nil }
        let pass = MTLRenderPassDescriptor()
        for (place, texture) in [parts, cover].enumerated() {
            pass.colorAttachments[place].texture = texture
            pass.colorAttachments[place].loadAction = .clear
            pass.colorAttachments[place].storeAction = .store
        }
        guard let pen = commands.makeRenderCommandEncoder(descriptor: pass) else { return nil }
        pen.setRenderPipelineState(sketch)
        pen.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        pen.endEncoding()
        guard let small = commands.makeBlitCommandEncoder() else { return nil }
        small.generateMipmaps(for: parts)
        small.generateMipmaps(for: cover)
        small.endEncoding()
        commands.commit()
        (self.device, self.queue, self.parts, self.cover) = (device, queue, parts, cover)
        (self.ground, self.rim, self.wall, self.person, self.flash, self.film) = (ground, rim, wall, person, flash, film)
    }
}

/// A stadium ready to be drawn: its walls, its people, and the picture of its court.
nonisolated final class Stadium: @unchecked Sendable {
    let kit: StadiumKit
    private let plan: StadiumPlan
    private let tiers: [StadiumPlan.Tier]
    private let walls, people: MTLBuffer
    private let many: UInt32
    private let court: MTLTexture

    init?(_ plan: StadiumPlan) {
        let built = plan.build()
        guard let kit = StadiumKit.shared, let picture = ArenaFiles.image(plan.name),
              let court = try? MTKTextureLoader(device: kit.device).newTexture(cgImage: picture, options: [.SRGB: false, .generateMipmaps: true]),
              let walls = kit.device.makeBuffer(bytes: built.walls, length: built.walls.count * MemoryLayout<Float>.stride),
              let people = kit.device.makeBuffer(bytes: built.people, length: built.people.count * MemoryLayout<StadiumPlan.Person>.stride) else { return nil }
        (self.kit, self.plan, self.tiers, self.court) = (kit, plan, built.tiers, court)
        (self.walls, self.people, many) = (walls, people, UInt32(built.tiers.last { $0.real }!.people.upperBound))
    }

    /// The pictures a view is drawn in, before the screen.
    final class Targets {
        fileprivate let smooth: MTLTexture
        fileprivate let scene: MTLTexture?

        init?(_ device: MTLDevice, _ size: CGSize, film: Bool) {
            let how = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: StadiumKit.format, width: Int(size.width), height: Int(size.height), mipmapped: film)
            how.usage = [.renderTarget, .shaderRead]
            how.storageMode = .private
            scene = film ? device.makeTexture(descriptor: how) : nil
            (how.textureType, how.sampleCount, how.mipmapLevelCount, how.usage) = (.type2DMultisample, StadiumKit.samples, 1, .renderTarget)
            if device.supportsFamily(.apple1), !Self.simulated { how.storageMode = .memoryless }
            guard let smooth = device.makeTexture(descriptor: how) else { return nil }
            self.smooth = smooth
        }

        #if targetEnvironment(simulator)
        private static let simulated = true
        #else
        private static let simulated = false
        #endif
    }

    func draw(_ shot: StadiumShot, points: CGSize, in targets: Targets, to screen: MTLTexture, _ commands: MTLCommandBuffer) {
        var look = look(shot, points)
        let whole = shot.air != nil
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = targets.smooth
        pass.colorAttachments[0].resolveTexture = targets.scene ?? screen
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .multisampleResolve
        pass.colorAttachments[0].clearColor = whole ? MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0) : MTLClearColor(red: 0.012, green: 0.014, blue: 0.022, alpha: 1)
        guard let pen = commands.makeRenderCommandEncoder(descriptor: pass) else { return }
        pen.setVertexBytes(&look, length: MemoryLayout.size(ofValue: look), index: 0)
        pen.setFragmentBytes(&look, length: MemoryLayout.size(ofValue: look), index: 0)

        func flat(_ how: MTLRenderPipelineState, _ width: Float, _ height: Float) {
            var size = SIMD2(width, height)
            pen.setRenderPipelineState(how)
            pen.setVertexBytes(&size, length: MemoryLayout.size(ofValue: size), index: 1)
            pen.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        }
        if whole { flat(kit.rim, 190, 190) }
        pen.setFragmentTexture(court, index: 0)
        flat(kit.ground, 29.8, 53.2)

        // From the court up to the last row: what is higher is over what is lower.
        for tier in tiers where tier.real || !whole {
            pen.setRenderPipelineState(kit.wall)
            pen.setVertexBuffer(walls, offset: 0, index: 1)
            pen.drawPrimitives(type: .triangle, vertexStart: tier.walls.lowerBound, vertexCount: tier.walls.count)
            pen.setRenderPipelineState(kit.person)
            pen.setVertexBuffer(people, offset: 0, index: 1)
            pen.setFragmentTexture(kit.parts, index: 0)
            pen.setFragmentTexture(kit.cover, index: 1)
            pen.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: tier.people.count, baseInstance: tier.people.lowerBound)
        }
        if shot.cheer > 0 {
            var many = whole ? many : UInt32(tiers.last!.people.upperBound)
            pen.setRenderPipelineState(kit.flash)
            pen.setVertexBytes(&many, length: 4, index: 2)
            pen.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: whole ? 1000 : 1700)
        }
        pen.endEncoding()

        guard let scene = targets.scene, let small = commands.makeBlitCommandEncoder() else { return }
        small.generateMipmaps(for: scene)
        small.endEncoding()
        let last = MTLRenderPassDescriptor()
        last.colorAttachments[0].texture = screen
        last.colorAttachments[0].loadAction = .dontCare
        last.colorAttachments[0].storeAction = .store
        guard let pen = commands.makeRenderCommandEncoder(descriptor: last) else { return }
        var film = [SIMD4(Float(shot.speed), Float(shot.glow), 0.5, Float(shot.light)), SIMD4(Float(shot.spin), Float(shot.opacity), Float(points.width / points.height), Float(shot.time))]
        pen.setRenderPipelineState(kit.film)
        pen.setFragmentBytes(&film, length: 32, index: 0)
        pen.setFragmentTexture(scene, index: 0)
        pen.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        pen.endEncoding()
    }

    /// `Look` in Stadium.metal.
    private struct Look {
        var camera, turn, shift, pit, rim, cheer, crowd, light, wall, around, warm, cool, lines, frame, net: SIMD4<Float>
    }

    private func look(_ shot: StadiumShot, _ points: CGSize) -> Look {
        func four(_ x: Double, _ y: Double = 0, _ z: Double = 0, _ w: Double = 0) -> SIMD4<Float> { SIMD4(Float(x), Float(y), Float(z), Float(w)) }
        func four(_ v: SIMD3<Double>) -> SIMD4<Float> { four(v.x, v.y, v.z) }
        let whole = shot.air != nil, size = plan.size
        // So far away that it is flat.
        let (lens, high) = shot.air.map { (16.35, 16.35 * points.height / 2 / ((points.width - 2 * $0) / size.width)) } ?? (shot.lens, shot.high)
        // Everyone, then every seven seconds a part of the stands.
        let moment = max(0, floor(shot.cheer / 7)), luck = { (seed: Double) in let x = sin(seed * 127.1) * 43758.5453; return x - floor(x) - 0.5 }
        let heart = moment == 0 ? (x: 0, y: 0, reach: 1e4) : (x: luck(moment) * 0.6 * size.width, y: luck(moment + 0.5) * 0.6 * size.height, reach: 0.45 * size.width)
        let unit = Court.half.length / Logo.half.width, logo = shot.logo, mix = { (a: Double, b: Double) in a + (b - a) * logo }
        let clay = plan.surface == .clay
        return Look(
            camera: four(0, 0, high),
            turn: four(cos(shot.turn), sin(shot.turn), lens, points.width / points.height),
            shift: four(shot.shift.x, shot.shift.y, shot.time, points.height / 2),
            pit: four(plan.pit), rim: four(plan.rim),
            cheer: four(shot.cheer - 7 * moment, heart.x, heart.y, heart.reach),
            crowd: whole ? four(0.92, 0.22, 14.8, moment) : four(0.96, 0.8, 31.6, moment),
            light: four(whole ? 1 : 1.02, whole ? 0.1 : 0.03, clay ? 0.55 : plan.surface == .grass ? 0.28 : 0.1, 1 - min(shot.lines.doubles, shot.lines.singles)),
            wall: four(plan.wall), around: four(plan.around),
            warm: clay ? four(1.08, 1.02, 0.92) : four(1.05, 1.01, 0.95), cool: clay ? four(0.98, 0.88, 0.82) : four(0.8, 0.9, 1.1),
            lines: four(shot.lines.doubles, shot.lines.singles, shot.bare ? 0 : 1, logo),
            frame: four(mix(Court.half.singles, Logo.half.height * unit), Court.half.length, mix(0.07, Logo.stroke * unit), mix(6.4, Logo.net * unit)),
            net: four(mix(0.1, Logo.stroke * unit), shot.bare ? 0 : 1)
        )
    }

    /// The court in metres, drawn larger than it is; the logo in the units of its file: half of its frame (the middle of its stroke), half
    /// of its net.
    enum Court { static let half = (length: 11.885, singles: 4.115), larger = 1.45 }
    enum Logo { static let half = (width: 293.25, height: 82.25), stroke = 13.5, net = 104.0, size = CGSize(width: 600, height: 208) }
}

// MARK: - The plan

/// A stadium in metres, and who is in it.
nonisolated struct StadiumPlan {
    /// The picture of its court, without its lines.
    let name: String
    let surface: Theme.ID.Surface
    /// Its wall, and the ground under its seats.
    let wall, around: SIMD3<Double>
    /// A rectangle with cut corners: half of its length, half of its width, the cut. The court; then each tier, from its first row to its last.
    let pit: SIMD3<Double>
    let stands: [(front: SIMD3<Double>, back: SIMD3<Double>)]
    /// What people wear, and how many out of a hundred.
    let wear: [(color: UInt32, many: Int)]

    var rim: SIMD3<Double> { stands.last!.back + SIMD3(0.9, 0.9, 0.4) }
    /// Of the whole stadium, with a little air around.
    var size: CGSize { CGSize(width: 2 * rim.y / 0.95, height: 2 * rim.x / 0.95) }

    static func of(_ court: Theme.ID) -> StadiumPlan {
        switch (court, court.surface) {
        case (_, .clay): clay
        case (_, .grass): wimbledon
        case (.usopen, _), (.canada, _), (.cincinnati, _): usopen
        default: ao
        }
    }

    private static let ao = StadiumPlan(
        name: "opening-ao", surface: .hard, wall: rgb(0x0c5a50), around: rgb(0x04528c), pit: [26.5, 14.8, 2],
        stands: [([27.2, 15.5, 2.3], [34, 24, 9]), ([34.8, 24.8, 9.3], [41.5, 34, 13.5]), ([42.7, 35.2, 14], [49.5, 46.5, 20])],
        wear: [(0x0d4299, 22), (0x1b62bb, 21), (0x0b2658, 15), (0xd9dee4, 14), (0xd6ccb8, 7), (0x7faede, 11), (0x111a2c, 5), (0xb84a3c, 3), (0xc79a4c, 2)]
    )
    private static let clay = StadiumPlan(
        name: "opening-clay", surface: .clay, wall: rgb(0x0f4a38), around: rgb(0xa43c19), pit: [26.5, 14.8, 0.02],
        stands: [([27.2, 15.5, 0.02], [30, 18.3, 0.02]), ([31, 19.3, 0.02], [42, 31, 0.02])],
        wear: [(0xc9b28c, 22), (0xdccdb0, 20), (0x8f7a5c, 11), (0xe9e7e0, 21), (0x22304f, 12), (0x7f93ad, 4), (0xa3492a, 10)]
    )
    private static let wimbledon = StadiumPlan(
        name: "opening-wimbledon", surface: .grass, wall: rgb(0x4a2c7d), around: rgb(0x2c6322), pit: [26, 14.8, 2],
        stands: [([26.7, 15.5, 2.3], [32, 20.6, 4.5]), ([32.8, 21.4, 4.9], [39, 27.6, 9])],
        wear: [(0x15522d, 21), (0x247440, 19), (0x0b2f1a, 16), (0xdfe1d9, 18), (0xd3c8ac, 10), (0x66429a, 8), (0x1b2a40, 4), (0x93b09c, 4)]
    )
    private static let usopen = StadiumPlan(
        name: "opening-usopen", surface: .hard, wall: rgb(0x123f2a), around: rgb(0x2c6b3c), pit: [26.5, 14.8, 4.5],
        stands: [([27.2, 15.5, 4.9], [34.6, 21, 7]), ([36.4, 22.7, 7.6], [47.3, 27.5, 10.4])],
        wear: [(0x152961, 19), (0x1f4ab2, 23), (0x0b1537, 13), (0xd9dce2, 18), (0xcfc6b6, 8), (0xb4323a, 7), (0x7f9fd2, 7), (0x1b1f28, 4)]
    )

    private static func rgb(_ hex: UInt32) -> SIMD3<Double> { SIMD3(Double(hex >> 16 & 0xff), Double(hex >> 8 & 0xff), Double(hex & 0xff)) / 255 }
    private static let hairs = [0x332926, 0x523b2b, 0x755438, 0xbd9461, 0xada8a8, 0x45332b, 0xf5f2eb, 0xe6d6b3].map(rgb)
    private static let laps = [0x3d4766, 0x6b758a, 0xa89680, 0x3d3d4a].map(rgb)
    private static let skins = [0xedbd9c, 0xd6a380, 0x94694f].map(rgb)

    /// `Person` in Stadium.metal: x, y, z, where they look; each colour, and a number of their own.
    struct Person { var at: SIMD4<Float>; var shirt, hair, lap, skin: SIMD4<UInt8> }
    /// Where a tier is in the walls and in the people. Not `real`: around the stadium, so that no edge is ever seen from inside.
    struct Tier { let walls, people: Range<Int>; let real: Bool }
    private typealias Point = SIMD2<Double>

    /// A side of a rectangle with cut corners, and its way out.
    private struct Side { let from, along: Point; let length: Double; let out: Point }

    private static func sides(_ o: SIMD3<Double>) -> [Side] {
        let (a, b, c) = (o.x, o.y, o.z)
        let corners: [Point] = [[b, c - a], [b, a - c], [b - c, a], [c - b, a], [-b, a - c], [-b, c - a], [c - b, -a], [b - c, -a]]
        return corners.indices.map { i in
            let along = corners[(i + 1) % 8] - corners[i], length = (along * along).sum().squareRoot()
            return Side(from: corners[i], along: along, length: length, out: Point(along.y, -along.x) / length)
        }
    }

    /// Floors, walls, stairs and people. `walls`: three vertices for each triangle, `Corner` in Stadium.metal.
    func build() -> (walls: [Float], people: [Person], tiers: [Tier]) {
        var luck = Dice(), stands = stands, walls: [Float] = [], people: [Person] = [], tiers: [Tier] = []
        people.reserveCapacity(60_000)
        while let back = stands.last?.back, back.x < 74 || back.y < 72 { stands.append((back + [1.3, 1.3, 0.55], back + [14.3, 14.3, 8.09])) }
        let shirts = wear.flatMap { Array(repeating: Self.rgb($0.color), count: $0.many) }

        func quad(_ kind: Float, _ corners: [(Point, Double)], along: Double = 1, up: Double = 1) {
            let on: [(Double, Double)] = [(0, 0), (along, 0), (along, up), (0, up)]
            for i in [0, 1, 2, 0, 2, 3] { walls += [Float(corners[i].0.x), Float(corners[i].0.y), Float(corners[i].1), kind, Float(on[i].0), Float(on[i].1)] }
        }
        func color(_ rgb: SIMD3<Double>, _ light: Double = 1) -> SIMD4<UInt8> {
            let c = rgb * light * 255
            return SIMD4(UInt8(min(255, c.x)), UInt8(min(255, c.y)), UInt8(min(255, c.z)), UInt8(255 * luck.next()))
        }

        // The wall around the court, and the path before the first row.
        let pit = Self.sides(pit), path = Self.sides(stands[0].front + [0.5, 0.5, 0.2])
        for i in 0..<8 {
            let p = pit[i].from, q = pit[(i + 1) % 8].from
            quad(1, [(p, 0), (q, 0), (q, 1.5), (p, 1.5)])
            quad(5, [(p, 1.5), (q, 1.5), (path[(i + 1) % 8].from, 1.5), (path[i].from, 1.5)])
        }

        var floor = 1.5
        for (number, stand) in stands.enumerated() {
            let front = Self.sides(stand.front), back = Self.sides(stand.back), slope = 0.46 + 0.13 * Double(number), start = (walls.count / 6, people.count)
            var top = floor
            func height(_ p: Point) -> Double { floor + slope * max(0, front.map { ((p - $0.from) * $0.out).sum() }.max()!) }
            func inside(_ p: Point) -> Bool { back.allSatisfy { ((p - $0.from) * $0.out).sum() <= 0 } }

            for (i, side) in front.enumerated() {
                let next = front[(i + 1) % 8].from
                if number > 0 { // over the last rows of the tier below
                    quad(2, [(side.from, floor - 2.3), (next, floor - 2.3), (next, floor), (side.from, floor)], along: side.length)
                    quad(3, [(side.from, floor), (next, floor), (next * 1.012, floor + 0.05), (side.from * 1.012, floor + 0.05)])
                }
                for k in 0..<10 {
                    let (s, t) = (Double(k) / 10, Double(k + 1) / 10)
                    let corners = [side.from + side.along * s, side.from + side.along * t, back[i].from + back[i].along * t, back[i].from + back[i].along * s].map { ($0, height($0)) }
                    top = max(top, corners.map(\.1).max()!)
                    quad(0, corners)
                }
            }
            var stairs: [(foot: Point, out: Point)] = []
            for side in front where side.length >= 4 {
                let many = Int((side.length / 9.5).rounded())
                for k in 0..<many {
                    let foot = side.from + side.along * ((Double(k) + 0.5) / Double(many)), half = side.along / side.length * 0.36
                    var deep = 0.0
                    while inside(foot + side.out * (deep + 0.1)) { deep += 0.1 }
                    let head = foot + side.out * deep, high = floor + slope * deep
                    quad(4, [(foot - half, floor), (foot + half, floor), (head + half, high), (head - half, high)], up: deep)
                    stairs.append((foot, side.out))
                }
            }

            // The rows follow the front of their tier, round at its corners.
            for row in 0..<60 {
                let deep = 0.52 * (Double(row) + 0.75)
                var some = false
                func sit(_ place: Point, _ out: Point) {
                    let p = place + out * (luck.next() - 0.5) * 0.18 + Point(-out.y, out.x) * (luck.next() - 0.5) * 0.2
                    guard inside(p + out * 0.25) else { return }
                    some = true
                    guard !stairs.contains(where: { let d = p - $0.foot; return abs(d.x * $0.out.y - d.y * $0.out.x) < 0.56 && (d * $0.out).sum() > 0 }), luck.next() > 0.012 else { return }
                    // Friends dress alike.
                    let like = sin(p.x / 1.7 + sin(p.y / 2.4) * 2) * sin(p.y / 2 + sin(p.x / 3.1) * 2)
                    let shirt = shirts[Int(min(0.999, max(0, luck.next() + 0.16 * like)) * Double(shirts.count))]
                    people.append(Person(
                        at: SIMD4(Float(p.x), Float(p.y), Float(floor + slope * deep + 0.6), Float(atan2(-out.y, -out.x) + (luck.next() + luck.next() - 1) * 0.55)),
                        shirt: color(shirt, 0.86 + 0.5 * luck.next()), hair: color(Self.hairs[Int(luck.next() * 8)]),
                        lap: color(Self.laps[Int(luck.next() * 4)]), skin: color(Self.skins[min(2, Int(luck.next() * 3.4))])
                    ))
                }
                for (i, side) in front.enumerated() {
                    let many = max(1, Int((side.length / 0.47).rounded())), next = front[(i + 1) % 8]
                    for k in 0..<many { sit(side.from + side.along * ((Double(k) + 0.5) / Double(many)) + side.out * deep, side.out) }
                    let from = atan2(side.out.y, side.out.x), turn = (atan2(next.out.y, next.out.x) - from + 2 * .pi).truncatingRemainder(dividingBy: 2 * .pi)
                    let around = Int((turn * deep / 0.47).rounded())
                    for k in 0..<around {
                        let angle = from + turn * (Double(k) + 0.5) / Double(around), out = Point(cos(angle), sin(angle))
                        sit(next.from + out * deep, out)
                    }
                }
                if !some, row > 3 { break }
            }
            tiers.append(Tier(walls: (number == 0 ? 0 : start.0)..<walls.count / 6, people: start.1..<people.count, real: number < self.stands.count))
            floor = top + 2.1
        }
        return (walls, people, tiers)
    }

    /// The same stadium each time.
    private struct Dice {
        private var seed: UInt64 = 11
        mutating func next() -> Double {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Double(seed >> 32) / 4294967296
        }
    }
}

import SwiftUI

/// The page's backdrop: the court surface, and at the top the stadium wall (behind the native bar) with
/// the tournament's band.
struct CourtBackground: View {
    /// Paints the ground around the court instead of the court.
    var outside = false
    @Environment(\.theme) private var theme

    var body: some View {
        ZStack(alignment: .top) {
            surface.ignoresSafeArea()
            VStack(spacing: 0) {
                ForEach(theme.band.indices, id: \.self) { i in
                    theme.band[i].color.frame(height: theme.band[i].height)
                }
                LinearGradient(colors: [theme.ink.opacity(0.3), .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: 24)
            }
            .background(alignment: .top) {
                theme.wall.frame(height: 1).background(theme.wall, ignoresSafeAreaEdges: .top)
            }
        }
        .accessibilityHidden(true)
    }

    private var surface: some View {
        CourtSurface(color: outside ? theme.outer : theme.court)
            .overlay { if theme.id == .wimbledon { MownGrass() } }
    }
}

/// Painted ground with its grain: clay dust, or the sand in hard court paint.
struct CourtSurface: View {
    let color: Color
    @Environment(\.theme) private var theme

    var body: some View {
        color.overlay {
            Image(.grain).resizable(resizingMode: .tile)
                .foregroundStyle(theme.isClay ? theme.ink : .white)
                .opacity(theme.id == .paris ? 0.04 : theme.isClay ? 0.1 : 0.07)
                .accessibilityHidden(true)
        }
    }
}

private struct MownGrass: View {
    var body: some View {
        Canvas { context, size in
            for (i, y) in stride(from: 0, to: size.height, by: 88).enumerated() {
                let stripe = CGRect(x: 0, y: y, width: size.width, height: 88)
                context.fill(Path(stripe), with: .color(Color(hex: i.isMultiple(of: 2) ? 0x3e6b2a : 0x477833)))
            }
        }
    }
}

/// The net: chalk tape over a dark mesh, a post at each end. Separates a title from the page.
struct Net: View {
    @Environment(\.theme) private var theme

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(theme.ink.opacity(0.3)))
            var mesh = Path()
            for x in stride(from: 0, to: size.width, by: 4) { mesh.addRect(CGRect(x: x, y: 0, width: 1, height: size.height)) }
            for y in stride(from: 0, to: size.height, by: 4) { mesh.addRect(CGRect(x: 0, y: y, width: size.width, height: 1)) }
            context.fill(mesh, with: .color(theme.ink.opacity(0.6)))
            context.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: 3)), with: .color(theme.chalk))
        }
        .frame(height: 12)
        .overlay {
            HStack { post; Spacer(); post }
        }
        .accessibilityHidden(true)
    }

    private var post: some View {
        RoundedRectangle(cornerRadius: 1).fill(theme.ink).frame(width: 4, height: 20)
    }
}

/// A painted court line.
struct ChalkLine: View {
    var axis = Axis.horizontal
    @Environment(\.theme) private var theme

    var body: some View {
        theme.chalk.opacity(0.92)
            .frame(width: axis == .vertical ? 2 : nil, height: axis == .horizontal ? 2 : nil)
            .accessibilityHidden(true)
    }
}

import Foundation

// Written by ios/scripts/stadiums.py: do not edit.
extension ArenaPhoto {
    /// The air around a stadium in its pictures.
    nonisolated static let margin = 0.045

    nonisolated static let all: [Theme.ID: ArenaPhoto] = [
        .clay: ArenaPhoto(height: 0.765, middle: 0.379, court: CGPoint(x: 0.541, y: 0.422)),
        .usopen: ArenaPhoto(height: 0.793, middle: 0.370, court: CGPoint(x: 0.499, y: 0.408)),
        .ao: ArenaPhoto(height: 0.761, middle: 0.375, court: CGPoint(x: 0.509, y: 0.417)),
        .wimbledon: ArenaPhoto(height: 0.776, middle: 0.387, court: CGPoint(x: 0.499, y: 0.430)),
        .indianwells: ArenaPhoto(height: 0.715, middle: 0.375, court: CGPoint(x: 0.500, y: 0.398)),
        .miami: ArenaPhoto(height: 0.783, middle: 0.430, court: CGPoint(x: 0.503, y: 0.474)),
        .montecarlo: ArenaPhoto(height: 0.747, middle: 0.376, court: CGPoint(x: 0.504, y: 0.484)),
        .madrid: ArenaPhoto(height: 0.879, middle: 0.432, court: CGPoint(x: 0.499, y: 0.488)),
        .rome: ArenaPhoto(height: 0.789, middle: 0.416, court: CGPoint(x: 0.499, y: 0.480)),
        .canada: ArenaPhoto(height: 0.780, middle: 0.426, court: CGPoint(x: 0.499, y: 0.470)),
        .cincinnati: ArenaPhoto(height: 0.785, middle: 0.407, court: CGPoint(x: 0.500, y: 0.463)),
        .shanghai: ArenaPhoto(height: 0.662, middle: 0.332, court: CGPoint(x: 0.512, y: 0.424)),
        .paris: ArenaPhoto(height: 0.707, middle: 0.353, court: CGPoint(x: 0.499, y: 0.391)),
    ]
}

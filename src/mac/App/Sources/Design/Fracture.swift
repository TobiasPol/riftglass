import SwiftUI

/// The crack of the app icon – long, short back, long – as the border between two sides.
/// `position` is where it runs (0…1 of the width); animatable, so it moves when a result arrives.
struct Fracture: Shape {
    enum Part {
        /// Only the crack itself, to stroke.
        case edge
        /// Everything to the right of it, to fill or clip.
        case trailing
    }

    var position: CGFloat
    var part = Part.edge
    /// Horizontal reach of the zigzag.
    var reach: CGFloat = 26

    var animatableData: CGFloat {
        get { position }
        set { position = newValue }
    }

    /// Offsets (in `reach`) by height, measured from the icon.
    private static let vertices: [(x: CGFloat, y: CGFloat)] = [(0.75, 0), (-0.45, 0.46), (0.3, 0.6), (-0.75, 1)]

    func path(in rect: CGRect) -> Path {
        let points = Self.vertices.map {
            CGPoint(x: rect.minX + rect.width * position + reach * $0.x, y: rect.minY + rect.height * $0.y)
        }
        return Path { path in
            path.addLines(points)
            if part == .trailing {
                path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
                path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
                path.closeSubpath()
            }
        }
    }

    /// Where the crack runs for a head-to-head win rate: the losing side has less room. The scale is
    /// stretched (one point of win rate moves it 4 % of the width), because lane matchups hardly ever leave
    /// 45–55 %; the number is always printed next to it.
    static func position(winRate: Double?) -> CGFloat {
        guard let winRate else { return 0.5 }
        return 0.5 + min(max((winRate - 0.5) * 4, -0.18), 0.18)
    }
}

import AppKit
import SwiftUI

/// The shard from the app icon, drawn from its facets.
struct RiftMark: View {
    var body: some View {
        Canvas { context, size in
            for facet in RiftMarkGeometry.facets {
                context.fill(Path(RiftMarkGeometry.path(facet.points, in: size)), with: .color(facet.color))
            }
            context.stroke(
                Path(RiftMarkGeometry.path(RiftMarkGeometry.crack, in: size, closed: false)),
                with: .color(Palette.onFacet),
                lineWidth: size.height * 0.022
            )
        }
        .aspectRatio(RiftMarkGeometry.aspectRatio, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

enum RiftMarkGeometry {
    static let aspectRatio: CGFloat = 124 / 148

    // The icon's points on its 256 grid.
    private static let top = CGPoint(x: 128, y: 58), bottom = CGPoint(x: 128, y: 206)
    private static let left = CGPoint(x: 66, y: 107), right = CGPoint(x: 190, y: 107)
    private static let innerLeft = CGPoint(x: 103, y: 107), innerRight = CGPoint(x: 153, y: 107)

    static let outline = [top, right, bottom, left]
    static let crack = [
        CGPoint(x: 94, y: 127), CGPoint(x: 122, y: 142), CGPoint(x: 137, y: 130), CGPoint(x: 165, y: 154)
    ]
    static let facets: [(points: [CGPoint], color: Color)] = [
        ([top, left, innerLeft], Palette.favour),
        ([top, innerLeft, innerRight], Palette.facet),
        ([top, innerRight, right], Palette.favour),
        ([left, innerLeft, bottom], Color(red: 0.180, green: 0.557, blue: 0.639)),
        ([innerLeft, innerRight, bottom], Color(red: 0.282, green: 0.702, blue: 0.780)),
        ([innerRight, right, bottom], Color(red: 0.122, green: 0.431, blue: 0.502))
    ]

    static func path(_ points: [CGPoint], in size: CGSize, closed: Bool = true, flipped: Bool = false) -> CGPath {
        let scale = size.height / 148
        let path = CGMutablePath()
        path.addLines(between: points.map {
            let y = ($0.y - 58) * scale
            return CGPoint(x: ($0.x - 66) * scale, y: flipped ? size.height - y : y)
        })
        if closed {
            path.closeSubpath()
        }
        return path
    }

    /// Template image for the menu bar: solid and cracked while League runs, an empty outline otherwise.
    static func menuBarImage(active: Bool) -> NSImage {
        let size = CGSize(width: 15 * aspectRatio, height: 15)
        let image = NSImage(size: size, flipped: false) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            let shard = path(outline, in: size, flipped: true)
            if active {
                context.addPath(shard)
                context.fillPath()
                context.setBlendMode(.clear)
                context.addPath(path(crack, in: size, closed: false, flipped: true))
                context.setLineWidth(1.2)
            } else {
                context.addPath(shard)
                context.clip()
                context.addPath(shard)
                context.setLineWidth(2.4) // half of it is clipped
            }
            context.strokePath()
            return true
        }
        image.isTemplate = true
        return image
    }
}

import DataKit
import SwiftUI

/// Icon from the `IconCache`; synchronous memory hit, otherwise loaded once.
struct IconView: View {
    let url: URL
    let icons: IconCache
    let size: CGFloat
    @State private var loaded: (url: URL, image: NSImage)?

    var body: some View {
        Group {
            if let image = icons.cachedImage(for: url) ?? (loaded?.url == url ? loaded?.image : nil) {
                Image(nsImage: image).resizable().interpolation(.high)
            } else {
                Self.missing(size: size)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        .task(id: url) {
            if let image = await icons.image(for: url) {
                loaded = (url, image)
            }
        }
    }

    static func missing(size: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(Palette.line)
            .frame(width: size, height: size)
    }
}

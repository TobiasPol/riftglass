import DataKit
import SwiftUI

/// Compact pill shown in the fountain when the player has enough gold for the next planned item.
/// The `favour` ring around the icon is the ready cue; solid fill, no `Material` blur in game (GPU cost).
struct ShopReadyOverlayView: View {
    let itemName: String
    let iconURL: URL?
    let icons: IconCache

    private static let iconSize: CGFloat = 26

    var body: some View {
        HStack(spacing: 9) {
            icon
            VStack(alignment: .leading, spacing: 0) {
                Text("Ready to buy")
                    .font(.name(11))
                    .tracking(0.6)
                    .foregroundStyle(Palette.favour)
                // Data Dragon already names the item in the client's language.
                Text(verbatim: itemName)
                    .font(.name(15))
                    .foregroundStyle(Palette.text)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(maxWidth: 220, alignment: .leading)
        }
        .padding(.leading, 6)
        .padding(.trailing, 12)
        .padding(.vertical, 6)
        .sheet()
        .overlay(
            RoundedRectangle(cornerRadius: SheetMetrics.cornerRadius, style: .continuous)
                .strokeBorder(Palette.line)
        )
        .accessibilityElement(children: .combine)
    }

    private var icon: some View {
        let shape = RoundedRectangle(cornerRadius: 4, style: .continuous)
        return Group {
            if let iconURL {
                IconView(url: iconURL, icons: icons, size: Self.iconSize)
            } else {
                Image(systemName: "bag.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Palette.favour)
                    .frame(width: Self.iconSize, height: Self.iconSize)
                    .background(Palette.raised, in: shape)
            }
        }
        .overlay(shape.strokeBorder(Palette.favour, lineWidth: 1.5))
        .accessibilityHidden(true)
    }
}

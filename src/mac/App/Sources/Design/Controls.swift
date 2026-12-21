import SwiftUI

/// The one main action of a surface.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .lineLimit(1)
            .padding(.horizontal, 12)
            .frame(minHeight: 28)
            .foregroundStyle(Palette.onFacet)
            .background(
                Palette.facet.opacity(configuration.isPressed ? 0.75 : 1),
                in: RoundedRectangle(cornerRadius: 5, style: .continuous)
            )
            .contentShape(Rectangle())
            .opacity(isEnabled ? 1 : 0.4)
    }
}

/// Everything next to it.
struct QuietButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .lineLimit(1)
            .padding(.horizontal, 9)
            .frame(minHeight: 28)
            .foregroundStyle(Palette.text)
            .background(
                isHovered || configuration.isPressed ? Palette.line : Palette.raised,
                in: RoundedRectangle(cornerRadius: 5, style: .continuous)
            )
            .contentShape(Rectangle())
            .opacity(isEnabled ? 1 : 0.4)
            .onHover { isHovered = $0 }
    }
}

/// Text tabs with a bar under the selected one: lanes and build options.
struct TabStrip<Value: Hashable>: View {
    let values: [Value]
    let selection: Value?
    let title: (Value) -> String
    let select: (Value) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(values, id: \.self) { value in
                let isSelected = value == selection
                Button { select(value) } label: {
                    Text(title(value))
                        .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                        .lineLimit(1)
                        .foregroundStyle(isSelected ? Palette.facet : Palette.secondaryText)
                        .frame(maxWidth: .infinity, minHeight: 28)
                        .overlay(alignment: .bottom) {
                            Rectangle().fill(isSelected ? Palette.facet : .clear).frame(height: 2)
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }
}

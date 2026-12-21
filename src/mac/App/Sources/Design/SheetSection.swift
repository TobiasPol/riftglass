import SwiftUI

/// A titled part of a sheet. Sections are separated by space, not boxed; only `raised` ones lie on
/// their own full-width plane.
struct SheetSection<Content: View>: View {
    let title: Text
    var raised = false
    @ViewBuilder let content: Content

    init(_ title: LocalizedStringKey, raised: Bool = false, @ViewBuilder content: () -> Content) {
        self.init(title: Text(title), raised: raised, content: content)
    }

    init(title: Text, raised: Bool = false, @ViewBuilder content: () -> Content) {
        self.title = title
        self.raised = raised
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            title.font(.name(16)).foregroundStyle(Palette.text).lineLimit(1)
                .accessibilityAddTraits(.isHeader)
            content
        }
        .padding(.horizontal, SheetMetrics.margin)
        .padding(.vertical, raised ? 11 : 0)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(raised ? Palette.raised : .clear)
    }
}

enum SheetMetrics {
    static let margin: CGFloat = 14
    static let cornerRadius: CGFloat = 8
}

/// A number over its caption.
struct Figure: View {
    let value: String
    let caption: LocalizedStringKey
    var color = Palette.text
    var size: CGFloat = 17

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(.figure(size)).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.7)
            Text(caption).font(.note).foregroundStyle(Palette.tertiaryText).lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Small print of a section.
struct SheetNote: View {
    let text: LocalizedStringKey

    init(_ text: LocalizedStringKey) {
        self.text = text
    }

    var body: some View {
        Text(text).font(.note).foregroundStyle(Palette.tertiaryText).fixedSize(horizontal: false, vertical: true)
    }
}

extension View {
    /// The sheet itself: dark in both system appearances, solid (no `Material` – GPU cost in game).
    func sheet() -> some View {
        background(Palette.ground)
            .clipShape(RoundedRectangle(cornerRadius: SheetMetrics.cornerRadius, style: .continuous))
            .foregroundStyle(Palette.text)
            .environment(\.colorScheme, .dark)
    }
}

/// Rows that wrap, for icon groups of varying width.
struct FlowLayout: Layout {
    var spacing: CGFloat = 12
    var lineSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        let frames = frames(width: proposal.width ?? .infinity, subviews: subviews)
        return CGSize(width: frames.map(\.maxX).max() ?? 0, height: frames.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        for (subview, frame) in zip(subviews, frames(width: bounds.width, subviews: subviews)) {
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: .unspecified)
        }
    }

    private func frames(width: CGFloat, subviews: Subviews) -> [CGRect] {
        var origin = CGPoint.zero
        var lineHeight: CGFloat = 0
        return subviews.map { subview in
            let size = subview.sizeThatFits(.unspecified)
            if origin.x > 0, origin.x + size.width > width {
                origin = CGPoint(x: 0, y: origin.y + lineHeight + lineSpacing)
                lineHeight = 0
            }
            defer {
                origin.x += size.width + spacing
                lineHeight = max(lineHeight, size.height)
            }
            return CGRect(origin: origin, size: size)
        }
    }
}

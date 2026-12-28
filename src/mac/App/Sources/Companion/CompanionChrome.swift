import LeagueKit
import OverlayKit
import SwiftUI

/// Mode, connection and the two panel controls; one crisp line above the content.
struct CompanionChromeBar: View {
    let model: AppModel

    var body: some View {
        let onRight = model.isDockedRight
        HStack(spacing: 7) {
            StatusDot(isConnected: model.isLCUConnected)
            Text(modeTitle)
                .font(.name(13))
                .foregroundStyle(Palette.text)
                .lineLimit(1)
            if model.mode == .champSelect, let queue = model.champSelect.queue {
                Text(queue.displayName)
                    .font(.label)
                    .foregroundStyle(Palette.tertiaryText)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            Spacer(minLength: 4)
            ChromeButton(
                systemName: onRight ? "sidebar.left" : "sidebar.right",
                label: String(localized: "Move panel to other side")
            ) { model.flipDockEdge() }
            ChromeButton(
                systemName: onRight ? "chevron.right" : "chevron.left",
                label: String(localized: "Collapse panel")
            ) { model.toggleCollapsed() }
        }
        .padding(.leading, SheetMetrics.margin)
        .padding(.trailing, SheetMetrics.margin - 6)
        .frame(height: 28)
        .background(Palette.ground)
    }

    private var modeTitle: String {
        switch model.mode {
        case .champSelect: String(localized: "Champ Select")
        case .postGame: String(localized: "Post-Game")
        default: String(localized: "Riftglass")
        }
    }
}

/// Icon-only chrome control: quiet at rest, lifts onto `raised` under the pointer.
private struct ChromeButton: View {
    let systemName: String
    let label: String
    let action: @MainActor () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(isHovered ? Palette.text : Palette.secondaryText)
                .frame(width: 22, height: 22)
                .background(
                    isHovered ? Palette.raised : .clear,
                    in: RoundedRectangle(cornerRadius: 4, style: .continuous)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .animation(.easeOut(duration: 0.12), value: isHovered)
        .help(label)
        .accessibilityLabel(label)
    }
}

/// The 34pt tab left on the edge while collapsed; the whole strip expands the panel.
struct CollapsedEdgeHandle: View {
    let model: AppModel
    @State private var isHovered = false

    var body: some View {
        let onRight = model.isDockedRight
        Button { model.toggleCollapsed() } label: {
            VStack(spacing: 10) {
                RiftMark().frame(height: 18)
                StatusDot(isConnected: model.isLCUConnected)
                pickedChampion
                Spacer(minLength: 0)
                Image(systemName: onRight ? "chevron.left" : "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(isHovered ? Palette.facet : Palette.secondaryText)
                    .frame(width: 22, height: 22)
                    .background(
                        isHovered ? Palette.line : Palette.raised,
                        in: RoundedRectangle(cornerRadius: 4, style: .continuous)
                    )
            }
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(isHovered ? Palette.raised.opacity(0.55) : .clear)
            .overlay(alignment: onRight ? .leading : .trailing) { accentEdge }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .animation(.easeOut(duration: 0.15), value: isHovered)
        .sheet()
        .help(String(localized: "Expand panel"))
        .accessibilityLabel(String(localized: "Expand panel"))
    }

    /// The hovered or locked champion in Champ Select, so the collapsed tab still says who you play.
    @ViewBuilder
    private var pickedChampion: some View {
        if model.mode == .champSelect, let championId = model.champSelect.championId {
            ChampionIcon(
                key: model.champSelect.key(of: championId),
                champSelect: model.champSelect,
                size: 24
            )
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(Palette.line, lineWidth: 1)
            }
            .padding(.top, 2)
        }
    }

    /// Cyan line toward the client, fading out at both ends so it reads as a seam, not a box.
    private var accentEdge: some View {
        let accent = Palette.favour.opacity(isHovered ? 0.9 : 0.45)
        return LinearGradient(
            stops: [
                .init(color: .clear, location: 0),
                .init(color: accent, location: 0.25),
                .init(color: accent, location: 0.75),
                .init(color: .clear, location: 1)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .frame(width: 1)
    }
}

/// Connection to the League client: a filled cyan dot when connected, a hollow ring while connecting.
struct StatusDot: View {
    let isConnected: Bool

    var body: some View {
        Circle()
            .fill(isConnected ? Palette.favour : .clear)
            .overlay { Circle().strokeBorder(isConnected ? .clear : Palette.tertiaryText, lineWidth: 1.2) }
            .frame(width: 7, height: 7)
            .accessibilityElement()
            .accessibilityLabel(
                isConnected
                    ? String(localized: "Connected to the client")
                    : String(localized: "Connecting to the client …")
            )
    }
}

extension AppModel {
    /// The panel sits right of the client unless placed left; the client lies on the opposite side.
    var isDockedRight: Bool {
        (dockPlacement?.edge ?? .right) == .right
    }
}

extension View {
    /// 1px seam on the side facing the League client; applied before `sheet()` so its corners are clipped.
    func clientEdgeHairline(dockedRight: Bool) -> some View {
        overlay(alignment: dockedRight ? .leading : .trailing) {
            Rectangle().fill(Palette.line).frame(width: 1)
        }
    }
}

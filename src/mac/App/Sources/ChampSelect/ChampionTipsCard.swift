import DataKit
import SwiftUI

/// Riot's tips: how to play the own champion, how to play against the lane opponent (open) and
/// against every other visible enemy (collapsed, so the panel stays short).
struct ChampionTipsCard: View {
    let coordinator: ChampSelectCoordinator

    var body: some View {
        let own = coordinator.championId.flatMap { id in coordinator.championDetails[id].map { (id, $0) } }
        let opponentId = coordinator.briefing.opponent?.championId
        // The lane opponent first, then the others in pick order.
        let enemies = coordinator.visibleEnemyIds
            .compactMap { id in coordinator.championDetails[id].flatMap { $0.enemyTips.isEmpty ? nil : (id, $0) } }
            .sorted { ($0.0 == opponentId ? 0 : 1) < ($1.0 == opponentId ? 0 : 1) }
        if own?.1.allyTips.isEmpty == false || !enemies.isEmpty {
            BriefingCard(title: "Tips", source: "Data: Riot") {
                if let (id, detail) = own, !detail.allyTips.isEmpty {
                    TipsSection(
                        title: String(localized: "Playing \(detail.name)"),
                        isLane: false,
                        championId: id,
                        tips: detail.allyTips,
                        coordinator: coordinator,
                        startsExpanded: true
                    )
                    .id("own-\(id)")
                }
                ForEach(enemies, id: \.0) { id, detail in
                    TipsSection(
                        title: String(localized: "Against \(detail.name)"),
                        isLane: id == opponentId,
                        championId: id,
                        tips: detail.enemyTips,
                        coordinator: coordinator,
                        startsExpanded: id == opponentId
                    )
                    // The opponent is guessed asynchronously and may change: a new identity re-opens it.
                    .id("\(id)-\(id == opponentId)")
                }
            }
        }
    }
}

private struct TipsSection: View {
    let title: String
    let isLane: Bool
    let championId: Int
    let tips: [String]
    let coordinator: ChampSelectCoordinator
    @State private var isExpanded: Bool

    init(
        title: String,
        isLane: Bool,
        championId: Int,
        tips: [String],
        coordinator: ChampSelectCoordinator,
        startsExpanded: Bool
    ) {
        self.title = title
        self.isLane = isLane
        self.championId = championId
        self.tips = tips
        self.coordinator = coordinator
        _isExpanded = State(initialValue: startsExpanded)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Button {
                withAnimation(.easeOut(duration: 0.15)) { isExpanded.toggle() }
            } label: {
                header.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if isExpanded {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(Array(tips.enumerated()), id: \.offset) { _, tip in
                        Text(tip)
                            .font(.system(size: 11))
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.leading, 9)
                .overlay(alignment: .leading) {
                    Capsule().fill(isLane ? Palette.accent.opacity(0.6) : Palette.hairline).frame(width: 2)
                }
                .padding(.leading, 6)
            }
        }
    }

    private var header: some View {
        HStack(spacing: 6) {
            ChampionIcon(key: coordinator.key(of: championId), champSelect: coordinator, size: 18)
            Text(title).font(.system(size: 11, weight: .semibold)).lineLimit(1)
            if isLane {
                Text("Your lane")
                    .font(.system(size: 9, weight: .medium))
                    .padding(.horizontal, 5).padding(.vertical, 1)
                    .background(Palette.accent.opacity(0.18), in: Capsule())
                    .foregroundStyle(Palette.accent)
            }
            Spacer(minLength: 4)
            if !isExpanded {
                Text("\(tips.count) tips").font(.system(size: 10)).foregroundStyle(Palette.tertiaryText)
            }
            Image(systemName: "chevron.right")
                .font(.system(size: 9, weight: .semibold))
                .rotationEffect(.degrees(isExpanded ? 90 : 0))
                .foregroundStyle(Palette.secondaryText)
        }
    }
}

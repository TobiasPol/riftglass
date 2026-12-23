import LeagueKit
import StatsKit
import SwiftUI

/// Shown for a few seconds at game start: champion + solo rank of all ten players. `stacked` puts the
/// teams in one narrow column (≈ 180 pt), which fits beside League's selection cards even on 16:10.
struct RanksBannerView: View {
    static let stackedWidth: CGFloat = 180

    let coordinator: InGameCoordinator
    var stacked = false

    var body: some View {
        Group {
            if stacked {
                VStack(alignment: .leading, spacing: 8) {
                    team("ORDER")
                    Rectangle().fill(Palette.line).frame(height: 1)
                    team("CHAOS")
                }
                .frame(width: Self.stackedWidth - 24, alignment: .leading)
            } else {
                HStack(alignment: .top, spacing: 12) {
                    team("ORDER")
                    Fracture(position: 0.5, reach: 8)
                        .stroke(Palette.line, style: StrokeStyle(lineWidth: 1.5, lineJoin: .miter))
                        .frame(width: 20)
                    team("CHAOS")
                }
                .fixedSize()
            }
        }
        .padding(12)
        .sheet()
    }

    private func team(_ side: String) -> some View {
        let players = coordinator.snapshot?.players.filter { $0.team == side } ?? []
        return VStack(alignment: .leading, spacing: 5) {
            ForEach(Array(players.enumerated()), id: \.offset) { _, player in
                HStack(spacing: 6) {
                    ChampionIcon(key: player.championKey, champSelect: coordinator.champSelect, size: 22)
                    Text(rankLabel(for: player))
                        .font(.figure(14))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .frame(width: 130, alignment: .leading)
                }
            }
        }
    }

    private func rankLabel(for player: LivePlayer) -> String {
        if player.isBot == true {
            return String(localized: "Bot")
        }
        return coordinator.ranks[player.displayID]?.label ?? "…"
    }
}

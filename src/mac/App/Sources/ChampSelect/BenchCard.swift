import StatsKit
import SwiftUI

/// ARAM: OP.GG tier and win rate of the own champion next to those on the bench. Statistics over all
/// players – the player decides (docs/COMPLIANCE.md).
struct BenchCard: View {
    let coordinator: ChampSelectCoordinator

    var body: some View {
        let bench = coordinator.bench
        if !bench.championIds.isEmpty {
            BriefingCard(title: "Your champion and the bench", source: "Data: OP.GG") {
                ForEach(bench.ranked, id: \.self) { id in
                    row(id, insight: bench.insights[id])
                }
                Text("ARAM win rates over all players – options, not a recommendation.")
                    .font(.system(size: 10)).foregroundStyle(Palette.tertiaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func row(_ id: Int, insight: ChampionInsight?) -> some View {
        HStack(spacing: 8) {
            ChampionIcon(key: coordinator.key(of: id), champSelect: coordinator, size: 24)
            Text(coordinator.name(of: id)).font(.system(size: 12, weight: .semibold)).lineLimit(1)
            if id == coordinator.championId {
                Text("you").font(.system(size: 10)).foregroundStyle(Palette.accent)
            }
            Spacer(minLength: 4)
            if let tier = insight?.tier {
                Text("Tier \(tier)").font(.system(size: 10)).foregroundStyle(Palette.secondaryText)
            }
            Text(insight?.winRate.map { percent($0) } ?? "–")
                .font(.system(size: 11).monospacedDigit())
                .foregroundStyle(Palette.secondaryText)
                .frame(width: 44, alignment: .trailing)
        }
    }
}

import StatsKit
import SwiftUI

/// ARAM: OP.GG tier and win rate of the own champion next to those on the bench. Statistics over all
/// players – the player decides (docs/COMPLIANCE.md).
struct BenchCard: View {
    let coordinator: ChampSelectCoordinator

    var body: some View {
        let bench = coordinator.bench
        if !bench.championIds.isEmpty {
            SheetSection("Your champion and the bench") {
                ForEach(bench.ranked, id: \.self) { id in
                    row(id, insight: bench.insights[id])
                }
                SheetNote("ARAM win rates over all players – options, not a recommendation.")
            }
        }
    }

    private func row(_ id: Int, insight: ChampionInsight?) -> some View {
        HStack(spacing: 10) {
            ChampionIcon(key: coordinator.key(of: id), champSelect: coordinator, size: 28)
            Text(coordinator.name(of: id)).font(.name(15)).lineLimit(1)
            if id == coordinator.championId {
                Text("you").font(.note).foregroundStyle(Palette.facet)
            }
            Spacer(minLength: 4)
            if let tier = insight?.tier {
                Text("Tier \(tier)").font(.label).foregroundStyle(Palette.secondaryText)
            }
            Text(insight?.winRate.map { percent($0) } ?? "–")
                .font(.figure(15))
                .foregroundStyle(insight?.winRate.map { Palette.winRate($0) } ?? Palette.tertiaryText)
                .frame(width: 38, alignment: .trailing)
        }
    }
}

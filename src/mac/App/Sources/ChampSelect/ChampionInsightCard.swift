import DataKit
import StatsKit
import SwiftUI

/// The own champion at a glance: OP.GG tier and trend, rates, damage type, skill priority, combos,
/// lane matchups it likes and dislikes, and late-game item options. Statistics, not instructions.
struct ChampionInsightCard: View {
    let coordinator: ChampSelectCoordinator
    let insight: ChampionInsight

    private var detail: ChampionDetail? {
        coordinator.championId.flatMap { coordinator.championDetails[$0] }
    }

    var body: some View {
        SheetSection("Champion stats") {
            VStack(alignment: .leading, spacing: 1) {
                headline
                if let profile = profileLine {
                    Text(profile).font(.label).foregroundStyle(Palette.secondaryText)
                }
            }
            figures
            if !insight.skillPriority.isEmpty {
                SkillPriorityRow(priority: insight.skillPriority, detail: detail)
            }
            if !insight.combos.isEmpty {
                ComboRows(combos: insight.combos)
            }
            // `beats` is sorted by the opponent's win rate; ascending puts the clearest win first.
            MatchupIconsRow(
                title: "Strong against",
                picks: insight.counters.beats.sorted { $0.winRate < $1.winRate },
                coordinator: coordinator,
                strong: true
            )
            MatchupIconsRow(
                title: "Weak against",
                picks: insight.counters.beatenBy,
                coordinator: coordinator,
                strong: false
            )
            if !insight.lateItems.isEmpty {
                lateItems
            }
        }
    }

    /// Place in the lane and how it moved since the last patch.
    private var headline: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            if let rank = insight.rank {
                Text(rankText(rank)).font(.name(15))
            }
            if let change = insight.rankChange, change != 0 {
                HStack(spacing: 1) {
                    Image(systemName: change > 0 ? "arrow.up" : "arrow.down").imageScale(.small)
                    Text(verbatim: "\(abs(change))")
                }
                .font(.label.monospacedDigit())
                .foregroundStyle(change > 0 ? Palette.favour : Palette.against)
                .help(String(localized: "Places gained or lost since the last patch"))
            }
        }
    }

    /// Columns of equal width, so the numbers stay put from champion to champion.
    private var figures: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .leading), count: 6), spacing: 0) {
            if let tier = insight.tier {
                Figure(value: "\(tier)", caption: "Tier", color: Self.tierColor(tier))
            }
            if let winRate = insight.winRate {
                Figure(value: percent(winRate), caption: "Win rate", color: Palette.winRate(winRate, margin: 0.01))
            }
            if let pick = insight.pickRate {
                Figure(value: percent(pick), caption: "Pick rate")
            }
            if let ban = insight.banRate {
                Figure(value: percent(ban), caption: "Ban rate")
            }
            if let kda = insight.kda {
                Figure(value: kda.formatted(.number.precision(.fractionLength(1))), caption: "KDA")
            }
            if let games = insight.games {
                Figure(value: games.formatted(.number.notation(.compactName)), caption: "Games")
            }
        }
    }

    /// OP.GG tier 1 (OP) … 5.
    private static func tierColor(_ tier: Int) -> Color {
        switch tier {
        case ...2: Palette.favour
        case 3: Palette.text
        default: Palette.against
        }
    }

    private func rankText(_ rank: Int) -> String {
        guard let role = coordinator.role, coordinator.mode.hasLanes else {
            return String(localized: "#\(rank) overall")
        }
        return String(localized: "#\(rank) in \(role.displayName)")
    }

    /// Damage type and difficulty, under the headline.
    private var profileLine: String? {
        let damage: String? = switch insight.damageType {
        case .physical: String(localized: "Physical damage")
        case .magic: String(localized: "Magic damage")
        case .hybrid: String(localized: "Mixed damage")
        case nil: nil
        }
        let difficulty = coordinator.championId.flatMap { coordinator.staticData?.champion($0)?.info?.difficulty }
        return switch (damage, difficulty) {
        case let (damage?, difficulty?): String(localized: "\(damage), difficulty \(difficulty)/10")
        case let (nil, difficulty?): String(localized: "Difficulty \(difficulty)/10")
        default: damage
        }
    }

    @ViewBuilder
    private var lateItems: some View {
        if let data = coordinator.staticData {
            InsightRow(title: "Late game") {
                ForEach(insight.lateItems.prefix(5), id: \.itemId) { item in
                    IconView(
                        url: coordinator.dataDragon.itemIconURL(item.itemId, version: data.version),
                        icons: coordinator.icons,
                        size: 24
                    )
                    .help(lateItemHelp(item, name: data.itemsById[item.itemId]?.name))
                }
            }
        }
    }

    private func lateItemHelp(_ item: ChampionInsight.LateItem, name: String?) -> String {
        let name = name ?? "Item \(item.itemId)"
        let games = item.games.formatted(.number.notation(.compactName))
        return String(localized: "\(name): \(percent(item.winRate)) win rate, \(games) games")
    }
}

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

    private var hasMatchupsOrItems: Bool {
        !insight.counters.beats.isEmpty || !insight.counters.beatenBy.isEmpty || !insight.lateItems.isEmpty
    }

    var body: some View {
        BriefingCard(title: "Champion stats", source: "Data: OP.GG") {
            VStack(alignment: .leading, spacing: 2) {
                headline
                if let profile = profileLine {
                    Text(profile).font(.system(size: 10)).foregroundStyle(Palette.secondaryText)
                }
            }
            StatStrip(insight: insight)
            if !insight.skillPriority.isEmpty || !insight.combos.isEmpty {
                Divider().overlay(Palette.hairline)
            }
            if !insight.skillPriority.isEmpty {
                SkillPriorityRow(priority: insight.skillPriority, detail: detail)
            }
            if !insight.combos.isEmpty {
                ComboRows(combos: insight.combos)
            }
            if hasMatchupsOrItems {
                Divider().overlay(Palette.hairline)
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

    private var headline: some View {
        HStack(alignment: .center, spacing: 6) {
            if let tier = insight.tier {
                OPGGTierBadge(tier: tier)
            }
            if let rank = insight.rank {
                Text(rankText(rank)).font(.system(size: 12, weight: .semibold))
            }
            if let change = insight.rankChange, change != 0 {
                HStack(spacing: 1) {
                    Image(systemName: change > 0 ? "arrow.up" : "arrow.down").imageScale(.small)
                    Text(verbatim: "\(abs(change))")
                }
                .font(.system(size: 10, weight: .medium).monospacedDigit())
                .foregroundStyle(change > 0 ? Palette.positive : Palette.negative)
                .help(String(localized: "Places gained or lost since the last patch"))
            }
            Spacer(minLength: 0)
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
        var parts: [String] = []
        switch insight.damageType {
        case .physical: parts.append(String(localized: "Physical damage"))
        case .magic: parts.append(String(localized: "Magic damage"))
        case .hybrid: parts.append(String(localized: "Mixed damage"))
        case nil: break
        }
        if let id = coordinator.championId, let difficulty = coordinator.staticData?.champion(id)?.info?.difficulty {
            parts.append(String(localized: "Difficulty \(difficulty)/10"))
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    @ViewBuilder
    private var lateItems: some View {
        if let data = coordinator.staticData {
            InsightRow(title: "Late game") {
                ForEach(insight.lateItems.prefix(5), id: \.itemId) { item in
                    IconView(
                        url: coordinator.dataDragon.itemIconURL(item.itemId, version: data.version),
                        icons: coordinator.icons,
                        size: 22
                    )
                    .help(lateItemHelp(item, name: data.itemsById[item.itemId]?.name))
                }
            }
        }
    }

    private func lateItemHelp(_ item: ChampionInsight.LateItem, name: String?) -> String {
        let name = name ?? "Item \(item.itemId)"
        let games = item.games.formatted(.number.notation(.compactName))
        return String(localized: "\(name): \(percent(item.winRate)) win rate · \(games) games")
    }
}

/// Win, pick and ban rate, KDA and sample in aligned columns, so they compare at a glance.
private struct StatStrip: View {
    let insight: ChampionInsight

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            if let winRate = insight.winRate {
                stat(percent(winRate), "Win rate", color: Self.color(winRate))
            }
            if let pick = insight.pickRate {
                stat(percent(pick), "Pick rate")
            }
            if let ban = insight.banRate {
                stat(percent(ban), "Ban rate")
            }
            if let kda = insight.kda {
                stat(kda.formatted(.number.precision(.fractionLength(2))), "KDA")
            }
            if let games = insight.games {
                stat(games.formatted(.number.notation(.compactName)), "Games")
            }
        }
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.03), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
    }

    private static func color(_ winRate: Double) -> Color {
        if winRate >= 0.51 {
            return Palette.positive
        }
        return winRate <= 0.49 ? Palette.negative : Palette.text
    }

    private func stat(_ value: String, _ label: LocalizedStringKey, color: Color = Palette.text) -> some View {
        VStack(spacing: 1) {
            Text(value).font(.system(size: 12, weight: .semibold).monospacedDigit()).foregroundStyle(color)
            Text(label).font(.system(size: 9)).foregroundStyle(Palette.tertiaryText).lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }
}

/// OP.GG tier 1 (OP) … 5, coloured from strong to weak.
struct OPGGTierBadge: View {
    let tier: Int

    var body: some View {
        Text("Tier \(tier)")
            .font(.system(size: 10, weight: .bold))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color.opacity(0.22), in: Capsule())
            .overlay(Capsule().strokeBorder(color.opacity(0.7)))
            .foregroundStyle(color)
    }

    private var color: Color {
        switch tier {
        case ...1: Palette.positive
        case 2: Palette.accent
        case 3: Palette.text
        default: Palette.negative
        }
    }
}

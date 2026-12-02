import Foundation

/// What OP.GG knows about one champion in one lane and queue, beyond its build: strength, how it
/// is played and which matchups it likes. Statistics, never instructions (docs/COMPLIANCE.md).
public struct ChampionInsight: Equatable, Sendable {
    public enum DamageType: String, Equatable, Sendable {
        case physical, magic, hybrid
    }

    /// A situational item for late in the game, with how often and how well it is built.
    public struct LateItem: Equatable, Sendable {
        public let itemId: Int
        public let winRate: Double
        public let pickRate: Double?
        public let games: Int

        public init(itemId: Int, winRate: Double, pickRate: Double?, games: Int) {
            self.itemId = itemId
            self.winRate = winRate
            self.pickRate = pickRate
            self.games = games
        }
    }

    /// OP.GG tier, 1 = OP … 5 = weak (ARAM: over all champions).
    public let tier: Int?
    /// Place in OP.GG's ranking of the lane (ARAM: of all champions).
    public let rank: Int?
    /// Place one patch earlier, for the trend.
    public let previousRank: Int?
    public let winRate: Double?
    public let pickRate: Double?
    public let banRate: Double?
    public let kda: Double?
    public let games: Int?
    public let damageType: DamageType?
    /// Abilities in the order they are maxed, e.g. `["Q", "W", "E"]`.
    public let skillPriority: [String]
    /// OP.GG's combo notation, e.g. `E + Q + W + A`.
    public let combos: [String]
    public let counters: LaneCounters
    public let lateItems: [LateItem]

    public init(
        tier: Int? = nil,
        rank: Int? = nil,
        previousRank: Int? = nil,
        winRate: Double? = nil,
        pickRate: Double? = nil,
        banRate: Double? = nil,
        kda: Double? = nil,
        games: Int? = nil,
        damageType: DamageType? = nil,
        skillPriority: [String] = [],
        combos: [String] = [],
        counters: LaneCounters = LaneCounters(beatenBy: [], beats: []),
        lateItems: [LateItem] = []
    ) {
        self.tier = tier
        self.rank = rank
        self.previousRank = previousRank
        self.winRate = winRate
        self.pickRate = pickRate
        self.banRate = banRate
        self.kda = kda
        self.games = games
        self.damageType = damageType
        self.skillPriority = skillPriority
        self.combos = combos
        self.counters = counters
        self.lateItems = lateItems
    }

    /// Places gained since the last patch (positive = climbed); nil without both ranks.
    public var rankChange: Int? {
        guard let rank, let previousRank else { return nil }
        return previousRank - rank
    }

    /// Late items with fewer games are noise (OP.GG lists sixth items from a few dozen games).
    static let minimumItemGames = 200

    /// Maps the insight fields of `lol_get_champion_analysis`. Nil when OP.GG has too little data for
    /// a tier or a skill priority (then the rest is empty as well).
    static func parse(_ value: NotationValue, excludingItems excluded: Set<Int> = []) -> ChampionInsight? {
        guard let data = value["data"] else { return nil }
        let stats = data["summary"]?["average_stats"]
        let insight = ChampionInsight(
            tier: stats?["tier"]?.int,
            rank: stats?["rank"]?.int ?? stats?["tier_data"]?["rank"]?.int,
            previousRank: stats?["tier_data"]?["rank_prev_patch"]?.int,
            winRate: stats?["win_rate"]?.double,
            pickRate: stats?["pick_rate"]?.double,
            banRate: stats?["ban_rate"]?.double,
            kda: stats?["kda"]?.double,
            games: stats?["play"]?.int,
            damageType: damageType(data["damage_type"]?.string),
            // A string list – the class is reused by shape (`FifthItem(["Q","W","E"],…)`), so read by path.
            skillPriority: data["skill_masteries"]?["ids"]?.list.compactMap(\.string) ?? [],
            combos: data["skill_combos"]?.list.compactMap { $0["name"]?.string } ?? [],
            counters: OPGGCounterProvider.laneCounters(from: value),
            lateItems: lateItems(data, excluding: excluded)
        )
        return insight.tier == nil && insight.skillPriority.isEmpty ? nil : insight
    }

    private static func damageType(_ value: String?) -> DamageType? {
        switch value?.uppercased() {
        case "AD": .physical
        case "AP": .magic
        case "BOTH", "HYBRID": .hybrid
        default: nil
        }
    }

    /// Fifth and sixth item options with enough games, most built first, without items the build
    /// already shows.
    private static func lateItems(_ data: NotationValue, excluding excluded: Set<Int>) -> [LateItem] {
        var seen = excluded
        let entries = (data["fifth_items"]?.list ?? []) + (data["sixth_items"]?.list ?? [])
        return entries.compactMap { entry -> LateItem? in
            guard let id = entry["ids"]?.ints.first, let games = entry["play"]?.int, games >= minimumItemGames,
                  let wins = entry["win"]?.double, seen.insert(id).inserted
            else { return nil }
            return LateItem(
                itemId: id,
                winRate: wins / Double(games),
                pickRate: entry["pick_rate"]?.double,
                games: games
            )
        }
        .sorted { $0.games > $1.games }
    }
}

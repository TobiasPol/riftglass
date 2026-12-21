import Foundation
import os

/// Source of the champion statistics shown next to the builds (tier, skill priority, matchups).
public protocol ChampionInsightProvider: Sendable {
    func insight(for champion: ChampionRef, role: Role, queue: BuildQueue, patch: String?) async throws
        -> ChampionInsight?
}

/// A provider that waits a moment after a failed request and can be told not to.
public protocol RetryableProvider: Sendable {
    func forgetFailures() async
}

/// Builds from OP.GG's public MCP server: one aggregated build per champion and role, with stats.
/// The same answer carries the `ChampionInsight`, so both cost one request.
public struct OPGGBuildProvider: BuildProvider, ChampionInsightProvider, RetryableProvider {
    static let fields = [
        "champion",
        "data.summary.average_stats.{play,win_rate,pick_rate,ban_rate,kda,tier,rank}",
        "data.summary.average_stats.tier_data.{rank,rank_prev_patch}",
        "data.runes.{primary_page_id,primary_rune_ids[],secondary_page_id,secondary_rune_ids[],"
            + "stat_mod_ids[],play,win}",
        "data.starter_items.{ids[],play,win}",
        "data.core_items.{ids[],play,win,pick_rate}",
        "data.boots.{ids[],play,win}",
        "data.fourth_items[].{ids[],play,win}",
        "data.summoner_spells.{ids[],play,win}",
        "data.skills.{order[],play,win}",
        "data.fifth_items[].{ids[],play,win,pick_rate}",
        "data.sixth_items[].{ids[],play,win,pick_rate}",
        "data.skill_masteries.{ids[],play}",
        "data.skill_combos[].{name}",
        "data.damage_type"
    ] + OPGGCounterProvider.fields

    private let client: OPGGClient
    private let cache: ResponseCache
    private let logger = Logger(subsystem: "de.polleydigital.riftglass", category: "OPGG")

    public init(client: OPGGClient = OPGGClient(), cache: ResponseCache = ResponseCache(name: "opgg-builds")) {
        self.client = client
        self.cache = cache
    }

    public func builds(
        for champion: ChampionRef,
        role: Role,
        queue: BuildQueue,
        patch: String?
    ) async throws -> [BuildOption] {
        let parsed = try await analysis(for: champion, role: role, queue: queue, patch: patch)
        let option = Self.buildOption(from: parsed, champion: champion, role: role, queue: queue)
        if option == nil {
            logger.info("OP.GG has no build for \(champion.key, privacy: .public) \(role.rawValue, privacy: .public)")
        }
        return option.map { [$0] } ?? []
    }

    public func insight(
        for champion: ChampionRef,
        role: Role,
        queue: BuildQueue,
        patch: String?
    ) async throws -> ChampionInsight? {
        let parsed = try await analysis(for: champion, role: role, queue: queue, patch: patch)
        // Late options may repeat the "Then" alternatives (they are the same items one slot later).
        let shown = Self.buildOption(from: parsed, champion: champion, role: role, queue: queue)?
            .itemBlocks.filter { $0.title != "Then" }.flatMap(\.itemIds) ?? []
        return ChampionInsight.parse(parsed, excludingItems: Set(shown))
    }

    /// One `lol_get_champion_analysis` answer per champion, lane, queue and patch. Concurrent callers
    /// (builds and insight) share the request; only an answer that parses is cached – an error text
    /// would otherwise stick for hours.
    private func analysis(
        for champion: ChampionRef,
        role: Role,
        queue: BuildQueue,
        patch: String?
    ) async throws -> NotationValue {
        let position = queue.usesRoles ? role.opggPosition : Role.middle.opggPosition
        // v2: with insight fields (tier rank, skill priority, combos, counters, late items).
        let cacheKey = "\(champion.key)-\(queue.rawValue)-\(position)-\(patch ?? "latest")-v2"
        return try await cache.load(cacheKey) { text in
            try OPGGNotation.parse(text)
        } fetch: { [client] in
            try await client.callTool("lol_get_champion_analysis", arguments: [
                "game_mode": .string(queue.opggGameMode),
                "champion": .string(champion.key.uppercased()),
                "position": .string(position),
                "desired_output_fields": .strings(Self.fields)
            ])
        }
    }

    /// Lets the next call ask OP.GG again right away (the player pressed "Try again").
    public func forgetFailures() async {
        await cache.forgetFailures()
    }

    /// Maps `lol_get_champion_analysis` output to a build option. Nil when OP.GG has too little data.
    static func buildOption(
        from value: NotationValue,
        champion: ChampionRef,
        role: Role,
        queue: BuildQueue = .ranked
    ) -> BuildOption? {
        guard let data = value["data"], let runes = data["runes"],
              let primary = runes["primary_page_id"]?.int, let secondary = runes["secondary_page_id"]?.int
        else { return nil }
        let perkIds = (runes["primary_rune_ids"]?.ints ?? []) + (runes["secondary_rune_ids"]?.ints ?? [])
            + (runes["stat_mod_ids"]?.ints ?? [])
        guard perkIds.count == 9 else { return nil }
        let summary = data["summary"]?["average_stats"]
        let stats = winRate(data["core_items"]).map {
            BuildOption.Stats(
                winRate: $0,
                pickRate: data["core_items"]?["pick_rate"]?.double,
                games: data["core_items"]?["play"]?.int ?? 0
            )
        }
        return BuildOption(
            id: "opgg-\(champion.key)-\(queue.rawValue)-\(role.rawValue)",
            title: title(summary: summary, queue: queue),
            role: role,
            championKey: champion.key,
            queue: queue,
            source: .opgg,
            runes: .init(primaryStyleId: primary, subStyleId: secondary, perkIds: perkIds),
            summonerSpells: data["summoner_spells"]?["ids"]?.ints ?? [],
            itemBlocks: itemBlocks(data),
            skillOrder: data["skills"]?["order"]?.list.compactMap(\.string) ?? [],
            stats: stats
        )
    }

    private static func itemBlocks(_ data: NotationValue) -> [BuildOption.ItemBlock] {
        let alternatives = data["fourth_items"]?.list.compactMap { $0["ids"]?.ints.first } ?? []
        let blocks: [(String, [Int])] = [
            ("Starter", data["starter_items"]?["ids"]?.ints ?? []),
            ("Core", data["core_items"]?["ids"]?.ints ?? []),
            ("Boots", data["boots"]?["ids"]?.ints ?? []),
            ("Then", Array(alternatives.prefix(3)))
        ]
        return blocks.filter { !$0.1.isEmpty }.map { BuildOption.ItemBlock(title: $0.0, itemIds: $0.1) }
    }

    private static func title(summary: NotationValue?, queue: BuildQueue) -> String {
        let base = switch queue {
        case .ranked: "OP.GG Build"
        case .flex: "OP.GG Build (Flex)"
        case .aram: "OP.GG ARAM Build"
        }
        guard let tier = summary?["tier"]?.int else { return base }
        return "\(base) · Tier \(tier)"
    }

    private static func winRate(_ entry: NotationValue?) -> Double? {
        guard let play = entry?["play"]?.double, play > 0, let win = entry?["win"]?.double else { return nil }
        return win / play
    }
}

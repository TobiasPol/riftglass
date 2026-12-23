import DataKit
import Foundation
import os
import StatsKit

/// A champion's ARAM: Mayhem augments in OP.GG's tier order, **split by rarity** – one selection
/// screen offers three augments of a single rarity, so a Silver augment only competes with other
/// Silver ones.
struct AugmentBoard: Equatable, Sendable {
    struct Entry: Equatable, Identifiable, Sendable {
        let stat: AugmentStat
        /// Localized name (CommunityDragon, matches the client), else OP.GG's English name.
        let name: String
        let iconURL: URL?
        /// Recent ARAM: Mayhem games (any champion) in which the player took this augment.
        var timesPicked = 0
        /// Riot's category (CommunityDragon); empty when unknown.
        var traits: Set<AugmentTrait> = []
        /// How it goes with the player's current build.
        var fit = BuildFocus.Fit.none

        var id: Int {
            stat.id
        }
    }

    struct Column: Equatable, Identifiable, Sendable {
        let rarity: AugmentRarity
        /// Best tier first, as on OP.GG.
        let entries: [Entry]

        var id: String {
            rarity.rawValue
        }
    }

    let championId: Int
    /// Prismatic, Gold, Silver – empty rarities are left out.
    let columns: [Column]

    var isEmpty: Bool {
        columns.allSatisfy(\.entries.isEmpty)
    }

    var iconURLs: [URL] {
        columns.flatMap { $0.entries.compactMap(\.iconURL) }
    }

    /// The board for this player and game: OP.GG's tier still decides, but **within** a tier come first
    /// what goes with the current build (`focus`), then what the player took more often. Counts only,
    /// never results – an augment win rate must not be shown or ranked by, not even the player's own
    /// (docs/COMPLIANCE.md).
    func personalised(pickCounts: [Int: Int], focus: BuildFocus? = nil) -> AugmentBoard {
        AugmentBoard(championId: championId, columns: columns.map { column in
            let entries = column.entries.map { entry in
                var entry = entry
                entry.timesPicked = pickCounts[entry.id] ?? 0
                entry.fit = focus?.fit(augmentId: entry.id, traits: entry.traits) ?? .none
                return entry
            }
            return Column(rarity: column.rarity, entries: entries.sorted { lhs, rhs in
                if lhs.stat.tier == rhs.stat.tier, (lhs.fit, lhs.timesPicked) != (rhs.fit, rhs.timesPicked) {
                    return (lhs.fit, lhs.timesPicked) > (rhs.fit, rhs.timesPicked)
                }
                return AugmentStat.tierListOrder(lhs.stat, rhs.stat)
            })
        })
    }

    /// `catalog` only refines the board (localized names, game icons, a rarity OP.GG left out); it may
    /// be empty. Augments without any rarity are no longer in the game and are dropped.
    static func make(championId: Int, stats: [AugmentStat], catalog: [Int: AugmentInfo]) -> AugmentBoard {
        var byRarity: [AugmentRarity: [Entry]] = [:]
        var seen = Set<Int>()
        for stat in stats.sorted(by: AugmentStat.tierListOrder) where seen.insert(stat.id).inserted {
            let info = catalog[stat.id]
            guard let rarity = stat.rarity.flatMap({ AugmentRarity(rawValue: $0.rawValue) }) ?? info?.rarity
            else { continue }
            var entry = Entry(stat: stat, name: info?.name ?? stat.name, iconURL: info?.iconURL ?? stat.iconURL)
            entry.traits = info?.traits ?? []
            byRarity[rarity, default: []].append(entry)
        }
        let columns = AugmentRarity.allCases.reversed().compactMap { rarity in
            byRarity[rarity].map { Column(rarity: rarity, entries: $0) }
        }
        return AugmentBoard(championId: championId, columns: columns)
    }
}

/// Loads boards for champ select and the in-game overlay. OP.GG's tier list is disk-cached (6 h) and
/// the catalog is held in memory, so the second load for the same champion costs nothing.
struct AugmentBoardLoader: Sendable {
    let provider = OPGGAugmentProvider()
    let catalog = AugmentCatalog(locale: GameDataLocale.communityDragon)
    private let logger = Logger(subsystem: "de.polleydigital.riftglass", category: "Augments")

    func board(championId: Int) async throws -> AugmentBoard {
        async let stats = provider.augments(championId: championId)
        let infos: [Int: AugmentInfo]
        do {
            infos = try await catalog.augments()
        } catch {
            // Localized names are a refinement; OP.GG's page has English names, rarities and icons.
            logger.notice("Augment catalog unavailable: \(String(describing: error), privacy: .public)")
            infos = [:]
        }
        return try await AugmentBoard.make(championId: championId, stats: stats, catalog: infos)
    }
}

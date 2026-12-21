import DataKit
import Foundation

/// What the player is building in the running game, as far as it tells augments apart: Riot tags items
/// and augments with damage and resilience. Haste, mana and utility are left out – nearly every build has
/// them. Uses only the player's own items and the planned build, never the enemies'.
struct BuildFocus: Equatable {
    enum Fit: Int, Comparable {
        case none
        /// Made for this kind of build.
        case build
        /// Upgrades an item the player has or plans.
        case item

        static func < (lhs: Fit, rhs: Fit) -> Bool {
            lhs.rawValue < rhs.rawValue
        }
    }

    /// Augment ID → the item it upgrades (Data Dragon 16.24.1). Bilgewater Cutlass needs its full variant ID:
    /// 3144 is Scout's Slingshot today.
    static let upgradedItem: [Int: Int] = [
        1317: 773_144, 1318: 3157, 1319: 6660, 1320: 6676, 1336: 3031, 1338: 6697, 1340: 3222, 1379: 4011, 1411: 3075,
        1996: 3057, 2140: 3074, 2143: 6610, 2157: 6333, 3150: 4646
    ]
    /// Items worth less say nothing about the build yet; until then the planned build counts.
    static let minimumValue = 2000

    private static let damageTags: Set = [
        "Damage", "SpellDamage", "CriticalStrike", "AttackSpeed", "OnHit", "ArmorPenetration", "MagicPenetration"
    ]
    private static let resilienceTags: Set = [
        "Health", "Armor", "SpellBlock", "MagicResist", "HealthRegen", "Tenacity"
    ]

    /// Damage, resilience, or both for a mixed build; empty when nothing is known.
    let traits: Set<AugmentTrait>
    /// Owned and planned items with everything they are made of.
    let itemIds: Set<Int>

    static func make(owned: [Int], planned: [Int], data: StaticData) -> BuildFocus {
        BuildFocus(
            traits: traits(of: owned, data: data) ?? traits(of: planned, data: data) ?? [],
            itemIds: withComponents(owned + planned, recipes: data.itemRecipes)
        )
    }

    func fit(augmentId: Int, traits augmentTraits: Set<AugmentTrait>) -> Fit {
        if let item = Self.upgradedItem[augmentId] {
            return itemIds.contains(item) ? .item : .none // no use without the item, whatever its category
        }
        return !traits.isEmpty && traits.isSubset(of: augmentTraits) ? .build : .none
    }

    /// Weighs items by price; one with both sides (Rod of Ages) counts half for each.
    private static func traits(of items: [Int], data: StaticData) -> Set<AugmentTrait>? {
        var damage = 0.0, resilience = 0.0
        for id in items {
            guard let item = data.itemsById[id], let tags = item.tags, let price = data.itemPrices[id] else { continue }
            let isDamage = !damageTags.isDisjoint(with: tags), isResilience = !resilienceTags.isDisjoint(with: tags)
            let value = Double(price) / (isDamage && isResilience ? 2 : 1)
            damage += isDamage ? value : 0
            resilience += isResilience ? value : 0
        }
        let total = damage + resilience
        guard total >= Double(minimumValue) else { return nil }
        switch damage / total {
        case 0.6...: return [.damage]
        case ..<0.4: return [.resilience]
        default: return [.damage, .resilience]
        }
    }

    /// Mode variants of an item (773031) carry the usual ID in the last four digits; both are included.
    private static func withComponents(_ items: [Int], recipes: [Int: [Int]]) -> Set<Int> {
        var seen = Set<Int>(), open = items
        while let id = open.popLast() {
            guard seen.insert(id).inserted else { continue }
            open += recipes[id] ?? []
        }
        return seen.union(seen.filter { $0 > 9999 }.map { $0 % 10000 })
    }
}

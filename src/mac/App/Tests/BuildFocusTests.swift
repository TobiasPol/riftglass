@testable import DataKit
import Foundation
@testable import Riftglass
import StatsKit
import Testing

struct BuildFocusTests {
    /// Prices and (shortened) tags from Data Dragon 16.24.1.
    private static func data() throws -> StaticData {
        let json = """
        {"3040": {"name": "Seraph's Embrace", "gold": {"total": 2900}, "tags": ["SpellDamage", "Mana"]},
         "6657": {"name": "Rod of Ages", "gold": {"total": 2600}, "tags": ["Health", "SpellDamage", "Mana"]},
         "3110": {"name": "Frozen Heart", "gold": {"total": 2500}, "tags": ["Armor", "Mana", "Aura", "AbilityHaste"]},
         "3068": {"name": "Sunfire Aegis", "gold": {"total": 2800}, "from": ["6660"], "tags": ["Health", "Armor"]},
         "3031": {"name": "Infinity Edge", "gold": {"total": 3500}, "tags": ["CriticalStrike", "Damage"]},
         "1056": {"name": "Doran's Ring", "gold": {"total": 400}, "tags": ["Health", "Lane", "SpellDamage"]}}
        """
        let items = try JSONDecoder().decode([String: ItemStub].self, from: Data(json.utf8))
        return StaticData(
            version: "16.24.1", championsById: [:], spellsById: [:], runesById: [:], runeStylesById: [:],
            itemsById: Dictionary(uniqueKeysWithValues: items.compactMap { key, stub in
                Int(key).map { ($0, stub.item) }
            })
        )
    }

    private struct ItemStub: Decodable {
        let name: String
        let gold: Item.Gold
        let from: [String]?
        let tags: [String]

        var item: Item {
            Item(name: name, image: DDImage(full: ""), gold: gold, from: from, tags: tags, specialRecipe: nil)
        }
    }

    private static let ownItems: [([Int], Set<AugmentTrait>)] = [
        ([3040, 6657, 3110], [.damage, .resilience]),
        ([3040, 6657, 3031], [.damage]),
        ([3068, 3110], [.resilience])
    ]

    @Test(arguments: ownItems)
    func ownItemsDecide(items: [Int], expected: Set<AugmentTrait>) throws {
        // The plan says damage, but what was bought counts.
        #expect(try BuildFocus.make(owned: items, planned: [3031], data: Self.data()).traits == expected)
    }

    @Test func plannedBuildCountsUntilSomethingIsBought() throws {
        let data = try Self.data()
        #expect(BuildFocus.make(owned: [1056], planned: [3068, 3110], data: data).traits == [.resilience])
        #expect(BuildFocus.make(owned: [1056], planned: [], data: data).traits.isEmpty)
    }

    @Test func itemUpgradesNeedTheItemOrOneBuiltFromIt() throws {
        let data = try Self.data()
        let tank = BuildFocus.make(owned: [3068], planned: [], data: data)
        #expect(tank.fit(augmentId: 1319, traits: [.damage]) == .item) // Upgrade Immolate, via Bami's Cinder
        // Upgrade Infinity Edge: the category would fit, but the item is missing.
        #expect(tank.fit(augmentId: 1336, traits: [.resilience]) == .none)
        #expect(tank.fit(augmentId: 1, traits: [.resilience, .damage]) == .build)
        let variant = BuildFocus.make(owned: [773_031], planned: [], data: data)
        #expect(variant.fit(augmentId: 1336, traits: []) == .item)
        let cutlass = BuildFocus.make(owned: [773_144], planned: [], data: data)
        let slingshot = BuildFocus.make(owned: [3144], planned: [], data: data)
        #expect(cutlass.fit(augmentId: 1317, traits: []) == .item)
        #expect(slingshot.fit(augmentId: 1317, traits: []) == .none)
    }

    @Test func mixedBuildsOnlyMarkAugmentsWithBothSides() throws {
        let mixed = try BuildFocus.make(owned: [3040, 6657, 3110], planned: [], data: Self.data())
        #expect(mixed.fit(augmentId: 1, traits: [.damage]) == .none)
        #expect(mixed.fit(augmentId: 1, traits: [.damage, .resilience]) == .build)
    }

    @Test func buildReordersOnlyWithinATierAndBeforePastPicks() throws {
        let stats = [(1, 0, 3.0), (2, 1, 3.0), (3, 1, 2.0), (1336, 1, 1.0), (5, 2, 1.0)].map {
            AugmentStat(id: $0.0, name: "\($0.0)", tier: $0.1, popularity: $0.2, rarity: .gold)
        }
        let catalog = [3: AugmentTrait.damage, 5: .damage].reduce(into: [Int: AugmentInfo]()) { result, entry in
            result[entry.key] = AugmentInfo(
                id: entry.key, name: "\(entry.key)", rarity: .gold, iconURL: nil, traits: [entry.value]
            )
        }
        let focus = try BuildFocus.make(owned: [3031], planned: [], data: Self.data())
        let board = AugmentBoard.make(championId: 1, stats: stats, catalog: catalog)
        let own = board.personalised(pickCounts: [2: 4], focus: focus)
        #expect(own.columns[0].entries.map(\.id) == [1, 1336, 3, 2, 5])
        #expect(own.columns[0].entries.map(\.fit) == [.none, .item, .build, .none, .build])
        // Items change during a game: adapting again starts from OP.GG's order, nothing sticks.
        #expect(own.personalised(pickCounts: [:]) == board)
    }
}

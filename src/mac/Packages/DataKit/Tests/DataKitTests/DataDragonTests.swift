@testable import DataKit
import Foundation
import Testing

/// Serves `tests/fixtures/ddragon/<file>` for any URL ending in that file name and counts requests.
actor FixtureFetcher: HTTPFetching {
    static let root: URL = {
        var url = URL(fileURLWithPath: #filePath)
        for _ in 0 ..< 7 {
            url.deleteLastPathComponent()
        }
        return url.appending(path: "tests/fixtures/ddragon")
    }()

    private(set) var requested: [URL] = []
    var offline = false

    func setOffline(_ value: Bool) {
        offline = value
    }

    func data(from url: URL) async throws -> Data {
        requested.append(url)
        if offline {
            throw URLError(.notConnectedToInternet)
        }
        return try Data(contentsOf: Self.root.appending(path: url.lastPathComponent))
    }
}

struct DataDragonTests {
    private let cache = FileManager.default.temporaryDirectory.appending(path: "riftglass-tests-\(UUID().uuidString)")

    @Test func latestVersionAndIndexedStaticData() async throws {
        let dragon = DataDragon(fetcher: FixtureFetcher(), cacheDirectory: cache)
        let version = try await dragon.latestVersion()
        #expect(version == "15.22.1")
        let data = try await dragon.staticData(version: version)
        #expect(data.champion(62)?.name == "Wukong")
        #expect(data.champion(62)?.id == "MonkeyKing")
        #expect(data.spellsById[4]?.name == "Blitz")
        #expect(data.itemsById[1056]?.name == "Dorans Ring")
        #expect(data.itemPrices[1056] == 400)
        #expect(data.champion(key: "MonkeyKing")?.name == "Wukong")
        #expect(data.champion(key: "monkeyking")?.name == "Wukong")
        #expect(data.runesById[8112]?.key == "Electrocute")
        #expect(data.runeStylesById[8200]?.name == "Zauberei")
    }

    @Test func secondLoadComesFromDiskCache() async throws {
        let fetcher = FixtureFetcher()
        _ = try await DataDragon(fetcher: fetcher, cacheDirectory: cache).staticData(version: "15.22.1")
        let firstCount = await fetcher.requested.count
        #expect(firstCount == 4)
        await fetcher.setOffline(true)
        let fresh = DataDragon(fetcher: fetcher, cacheDirectory: cache)
        let data = try await fresh.staticData(version: "15.22.1")
        #expect(data.champion(103)?.name == "Ahri")
        #expect(await fetcher.requested.count == firstCount)
        #expect(try await fresh.latestVersion() == "15.22.1") // offline → newest cached version
    }

    @Test func offlineWithoutCacheThrows() async {
        let fetcher = FixtureFetcher()
        await fetcher.setOffline(true)
        await #expect(throws: URLError.self) {
            try await DataDragon(fetcher: fetcher, cacheDirectory: cache).latestVersion()
        }
    }

    @Test func assetURLs() async throws {
        let dragon = DataDragon(fetcher: FixtureFetcher(), cacheDirectory: cache)
        let ahri = try #require(try await dragon.staticData(version: "15.22.1").champion(103))
        #expect(dragon.championIconURL(ahri, version: "15.22.1").absoluteString
            == "https://ddragon.leagueoflegends.com/cdn/15.22.1/img/champion/Ahri.png")
        #expect(dragon.itemIconURL(1056, version: "15.22.1").lastPathComponent == "1056.png")
        #expect(dragon.runeIconURL("perk-images/x.png").absoluteString
            == "https://ddragon.leagueoflegends.com/cdn/img/perk-images/x.png")
    }

    /// `tiles/Fiddlesticks_0.jpg` answers 403; every other champion uses its key (checked for 16.24.1).
    @Test func artworkNamesFollowTheKeyExceptFiddlesticks() throws {
        func champion(_ key: String) throws -> Champion {
            let json = #"{"id":"\#(key)","key":"1","name":"x","image":{"full":"x.png"}}"#
            return try JSONDecoder().decode(Champion.self, from: Data(json.utf8))
        }
        let dragon = DataDragon(fetcher: FixtureFetcher(), cacheDirectory: cache)
        #expect(try dragon.championArtURL(champion("LeeSin")).absoluteString
            == "https://ddragon.leagueoflegends.com/cdn/img/champion/tiles/LeeSin_0.jpg")
        #expect(try dragon.championArtURL(champion("Fiddlesticks")).lastPathComponent == "FiddleSticks_0.jpg")
    }

    @Test func offlineLatestVersionSkipsIncompleteOrOtherLocaleDirectories() async throws {
        let fetcher = FixtureFetcher()
        _ = try await DataDragon(fetcher: fetcher, cacheDirectory: cache).staticData(version: "15.22.1")
        // Incomplete newer version (only one file) and a different-locale directory must be ignored offline.
        let newerIncomplete = cache.appending(path: "16.1.1/de_DE", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: newerIncomplete, withIntermediateDirectories: true)
        try Data("{}".utf8).write(to: newerIncomplete.appending(path: "champion.json"))
        let otherLocale = cache.appending(path: "16.2.1/en_US", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: otherLocale, withIntermediateDirectories: true)
        for name in ["champion.json", "summoner.json", "item.json", "runesReforged.json"] {
            try Data("{}".utf8).write(to: otherLocale.appending(path: name))
        }
        await fetcher.setOffline(true)
        let offline = DataDragon(fetcher: fetcher, cacheDirectory: cache)
        #expect(try await offline.latestVersion() == "15.22.1")
    }

    @Test func statShardMapping() {
        #expect(StatShard.shard(5008)?.name == "Adaptive Force")
        #expect(StatShard.shard(5005)?.iconPath == "perk-images/StatMods/StatModsAttackSpeedIcon.png")
        #expect(StatShard.shard(5001)?.name == "Health Scaling")
        #expect(StatShard.shard(5013)?.name == "Tenacity & Slow Resist")
        #expect(StatShard.shard(9999) == nil)
    }

    @Test func itemRecipesExtractsComponentIds() throws {
        let json = """
        {
          "data": {
            "3118": {
              "name": "Malignance",
              "image": {"full": "3118.png"},
              "gold": {"total": 2700},
              "from": ["3802", "3108"]
            },
            "1056": {"name": "Doran's Ring", "image": {"full": "1056.png"}, "gold": {"total": 400}}
          }
        }
        """
        let container = try JSONDecoder().decode(DataContainer<Item>.self, from: Data(json.utf8))
        let staticData = StaticDataBuilder.build(
            version: "15.22.1",
            champions: [],
            spells: [],
            items: container.data,
            styles: []
        )
        #expect(staticData.itemRecipes == [3118: [3802, 3108]])
        #expect(staticData.itemEvolutions.isEmpty)
    }

    /// Shapes from Data Dragon 16.24.1: Muramana only has `specialRecipe`; Prowler's Claw has one too but
    /// is sold in the shop.
    @Test func itemsThatDevelopKnowTheirOrigin() throws {
        let json = """
        {"data": {
          "3004": {"name": "Manamune", "image": {"full": "3004.png"}, "from": ["3070", "3133", "1036"],
                   "gold": {"total": 2900, "purchasable": true}},
          "3042": {"name": "Muramana", "image": {"full": "3042.png"}, "specialRecipe": 3004,
                   "gold": {"total": 2900, "purchasable": false}},
          "3866": {"name": "Runic Compass", "image": {"full": "3866.png"}, "specialRecipe": 3865,
                   "gold": {"total": 400, "purchasable": false}},
          "3867": {"name": "Bounty of Worlds", "image": {"full": "3867.png"}, "specialRecipe": 3866,
                   "gold": {"total": 400, "purchasable": false}},
          "3171": {"name": "Crimson Lucidity", "image": {"full": "3171.png"}, "from": ["3158"],
                   "gold": {"total": 900, "purchasable": true}},
          "446693": {"name": "Prowler's Claw", "image": {"full": "446693.png"}, "specialRecipe": 220007,
                     "gold": {"total": 1000, "purchasable": true}}
        }}
        """
        let container = try JSONDecoder().decode(DataContainer<Item>.self, from: Data(json.utf8))
        let data = StaticDataBuilder.build(version: "1", champions: [], spells: [], items: container.data, styles: [])
        #expect(data.itemEvolutions == [3042: 3004, 3866: 3865, 3867: 3865])
        #expect(data.itemRecipes == [
            3004: [3070, 3133, 1036], 3042: [3004], 3171: [3158], 3866: [3865], 3867: [3866]
        ])
    }
}

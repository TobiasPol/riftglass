@testable import DataKit
import Foundation
import Testing

struct ChampionDetailTests {
    private let cache = FileManager.default.temporaryDirectory.appending(path: "riftglass-tests-\(UUID().uuidString)")

    @Test func loadsTipsAndAbilityNamesAndCachesThem() async throws {
        let fetcher = FixtureFetcher()
        let dragon = DataDragon(fetcher: fetcher, cacheDirectory: cache, locale: "en_US")
        let detail = try await dragon.championDetail(key: "Ahri", version: "16.23.1")
        #expect(detail.name == "Ahri")
        #expect(detail.allyTips.count == 3 && detail.enemyTips.count == 2)
        #expect(detail.abilityName("q") == "Orb of Deception")
        #expect(detail.abilityName("R") == "Spirit Rush")
        #expect(detail.abilityName("A") == nil)
        #expect(detail.passive?.name == "Essence Theft")
        _ = try await dragon.championDetail(key: "Ahri", version: "16.23.1")
        let requested = await fetcher.requested
        #expect(requested.count == 1)
        #expect(requested.first?.path.hasSuffix("16.23.1/data/en_US/champion/Ahri.json") == true)
    }

    @Test func missingTipsAndMarkupAreCleaned() throws {
        let json = Data("""
        {"id": "KSante", "name": "K'Sante", "allytips": ["", "Use <br>walls"], "spells": []}
        """.utf8)
        let detail = try JSONDecoder().decode(ChampionDetail.self, from: json)
        #expect(detail.allyTips == ["Use walls"])
        #expect(detail.enemyTips.isEmpty)
        #expect(detail.abilityName("Q") == nil)
    }
}

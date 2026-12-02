import Foundation
@testable import StatsKit
import Testing

struct ChampionInsightTests {
    private let ahri = ChampionRef(id: 103, key: "Ahri")

    private func provider(_ fixture: String) throws -> (OPGGBuildProvider, FakePoster) {
        let poster = try FakePoster(response: Fixture.data(fixture))
        let directory = FileManager.default.temporaryDirectory.appending(path: "rg-\(UUID().uuidString)")
        let provider = OPGGBuildProvider(
            client: OPGGClient(poster: poster),
            cache: ResponseCache(name: "t", directory: directory)
        )
        return (provider, poster)
    }

    @Test func rankedInsightFromRecordedResponse() async throws {
        let (provider, poster) = try provider("opgg/ahri-mid-insight.json")
        let insight = try #require(try await provider.insight(for: ahri, role: .middle, queue: .ranked, patch: nil))
        #expect(insight.tier == 1 && insight.rank == 1 && insight.previousRank == 3)
        #expect(insight.rankChange == 2)
        #expect(insight.winRate == 0.51 && insight.pickRate == 0.12 && insight.banRate == 0.04)
        #expect(insight.kda == 2.55 && insight.games == 312_336)
        #expect(insight.damageType == .magic)
        #expect(insight.skillPriority == ["Q", "W", "E"])
        #expect(insight.combos.first == "A + W + A" && insight.combos.count == 5)
        // `winRate` is the other champion's; Malphite (499 games) passes the 200-game floor.
        #expect(insight.counters.beats.map(\.name) == ["Ezreal", "Smolder", "Malphite"])
        #expect(insight.counters.beatenBy.first?.name == "Naafiri")
        // Sixth items (≤ 50 games) are dropped; core items (3157) are not repeated.
        #expect(insight.lateItems.map(\.itemId) == [3089, 3135])
        #expect(abs((insight.lateItems.last?.winRate ?? 0) - 1628.0 / 2899.0) < 0.0001)
        // Builds and insight share one answer.
        let builds = try await provider.builds(for: ahri, role: .middle, queue: .ranked, patch: nil)
        #expect(builds.first?.itemBlocks.map(\.title) == ["Starter", "Core", "Boots", "Then"])
        #expect(await poster.bodies.count == 1)
    }

    @Test func aramInsightHasNoCountersAndNoBanRate() async throws {
        let (provider, _) = try provider("opgg/ahri-aram-insight.json")
        let insight = try #require(try await provider.insight(for: ahri, role: .utility, queue: .aram, patch: nil))
        #expect(insight.tier == 2 && insight.rank == 21)
        #expect(insight.rankChange == -2)
        #expect(insight.banRate == nil)
        #expect(insight.counters.beats.isEmpty && insight.counters.beatenBy.isEmpty)
        #expect(insight.skillPriority == ["Q", "W", "E"])
    }

    @Test func insufficientDataYieldsNoInsight() throws {
        let text = try OPGGClient.text(fromResponse: Fixture.data("opgg/kaisa-jungle-nodata.json"))
        #expect(try ChampionInsight.parse(OPGGNotation.parse(text)) == nil)
    }

    @Test func requestAsksForInsightFields() async throws {
        let (provider, poster) = try provider("opgg/ahri-mid-insight.json")
        _ = try await provider.builds(for: ahri, role: .middle, queue: .ranked, patch: nil)
        let body = try #require(await poster.bodies.first)
        let request = try JSONSerialization.jsonObject(with: body) as? [String: Any]
        let arguments = (request?["params"] as? [String: Any])?["arguments"] as? [String: Any]
        let fields = try #require(arguments?["desired_output_fields"] as? [String])
        #expect(fields.contains("data.skill_masteries.{ids[],play}"))
        #expect(fields.contains("data.damage_type"))
        #expect(fields.contains { $0.hasPrefix("data.strong_counters[]") })
    }
}

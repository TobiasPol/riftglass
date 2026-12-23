import Foundation
@testable import StatsKit
import Testing

/// Spellings OP.GG's matchup guide accepted on 2026-12-21; the plain keys of the first twelve were rejected
/// ("Invalid position or champion specified").
struct ChampionNameTests {
    private static let accepted = [
        ("AurelionSol", "Aurelion Sol", "AURELION_SOL"),
        ("DrMundo", "Dr. Mundo", "DR_MUNDO"),
        ("JarvanIV", "Jarvan IV", "JARVAN_IV"),
        ("LeeSin", "Lee Sin", "LEE_SIN"),
        ("MasterYi", "Master Yi", "MASTER_YI"),
        ("MissFortune", "Miss Fortune", "MISS_FORTUNE"),
        ("MonkeyKing", "Wukong", "WUKONG"),
        ("Nunu", "Nunu & Willump", "NUNU_WILLUMP"),
        ("Renata", "Renata Glasc", "RENATA_GLASC"),
        ("TahmKench", "Tahm Kench", "TAHM_KENCH"),
        ("TwistedFate", "Twisted Fate", "TWISTED_FATE"),
        ("XinZhao", "Xin Zhao", "XIN_ZHAO"),
        ("KogMaw", "Kog'Maw", "KOGMAW"),
        ("KSante", "K'Sante", "KSANTE"),
        ("RekSai", "Rek'Sai", "REKSAI"),
        ("Ahri", "Ahri", "AHRI")
    ]

    @Test func namesUseOPGGsSpelling() {
        for (key, name, expected) in Self.accepted {
            #expect(ChampionRef(id: 1, key: key, name: name).opggName == expected)
        }
        #expect(ChampionRef(id: 103, key: "Ahri").opggName == "AHRI")
    }

    /// The bug: `LEESIN` and `MONKEYKING` were sent, so these matchups never loaded.
    @Test func matchupGuideIsAskedWithOPGGsSpelling() async throws {
        let poster = try FakePoster(response: Fixture.data("opgg/ahri-zed-mid-guide.json"))
        let directory = FileManager.default.temporaryDirectory.appending(path: "rg-\(UUID())")
        let provider = OPGGMatchupProvider(
            client: OPGGClient(poster: poster),
            cache: ResponseCache(name: "t", directory: directory)
        )
        _ = try await provider.matchup(
            my: ChampionRef(id: 64, key: "LeeSin", name: "Lee Sin"),
            against: ChampionRef(id: 62, key: "MonkeyKing", name: "Wukong"),
            role: .jungle
        )
        let body = try #require(await poster.bodies.first.flatMap { String(data: $0, encoding: .utf8) })
        #expect(body.contains(#""my_champion":"LEE_SIN""#) && body.contains(#""opponent_champion":"WUKONG""#))
    }
}

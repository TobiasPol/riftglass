import Foundation
@testable import LeagueKit
import Testing

struct AugmentPickRecordTests {
    /// Recorded 2026-12-21: two Mayhem games (the second with six entries) and a ranked one.
    @Test func readsOnlyMayhemGamesFromTheMatchHistory() async throws {
        let lcu = try FakeLCU(responses: [MatchHistory.path: Fixture.data("lcu/match-history.json")])
        let picks = try await lcu.recentAugmentPicks()
        #expect(picks == [
            AugmentPickRecord(gameId: 1003, championId: 13, augmentIds: [1030, 1138, 1416, 1311]),
            AugmentPickRecord(gameId: 1002, championId: 99, augmentIds: [3176, 3172, 3078, 3159, 1211, 1046])
        ])
    }

    @Test func mergingKeepsOlderGamesAndReplacesKnownOnes() {
        let stored = [1, 2, 3].map { AugmentPickRecord(gameId: $0, championId: 1, augmentIds: [Int($0)]) }
        let recent = [
            AugmentPickRecord(gameId: 4, championId: 1, augmentIds: [4]),
            AugmentPickRecord(gameId: 3, championId: 1, augmentIds: [30])
        ]
        let merged = stored.merging(recent, limit: 3)
        #expect(merged.map(\.gameId) == [4, 3, 2])
        #expect(merged[1].augmentIds == [30])
    }

    @Test func countsGamesPerAugment() {
        let picks = [
            AugmentPickRecord(gameId: 1, championId: 1, augmentIds: [7, 7, 8]),
            AugmentPickRecord(gameId: 2, championId: 2, augmentIds: [7])
        ]
        #expect(picks.pickCounts == [7: 2, 8: 1])
    }
}

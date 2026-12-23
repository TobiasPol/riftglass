import Foundation

/// The augments the player had in one finished ARAM: Mayhem game.
public struct AugmentPickRecord: Codable, Equatable, Sendable {
    public let gameId: Int64
    public let championId: Int
    /// May contain entries that were no choice (set bonuses, headliners); match them against a
    /// champion's augment list before showing any.
    public let augmentIds: [Int]

    public init(gameId: Int64, championId: Int, augmentIds: [Int]) {
        self.gameId = gameId
        self.championId = championId
        self.augmentIds = augmentIds
    }
}

public extension [AugmentPickRecord] {
    /// Adds newly read games in front; a game already known is replaced, the oldest fall out.
    func merging(_ newer: [AugmentPickRecord], limit: Int) -> [AugmentPickRecord] {
        let known = Set(newer.map(\.gameId))
        return Array((newer + filter { !known.contains($0.gameId) }).sorted { $0.gameId > $1.gameId }.prefix(limit))
    }

    /// How many games each augment was taken in.
    var pickCounts: [Int: Int] {
        reduce(into: [:]) { counts, record in
            for id in Set(record.augmentIds) {
                counts[id, default: 0] += 1
            }
        }
    }
}

public extension LCURequesting {
    /// Augments of the player's recent ARAM: Mayhem games, newest first. The answer lists only the
    /// player's own entry per game; results are not read – augment win rates are never derived
    /// (docs/COMPLIANCE.md).
    func recentAugmentPicks() async throws -> [AugmentPickRecord] {
        let history: MatchHistory = try await get(MatchHistory.path)
        return history.games.games.compactMap(\.augmentPicks)
    }
}

/// `GET /lol-match-history/v1/products/lol/current-summoner/matches` (reduced).
struct MatchHistory: Decodable {
    static let path = "/lol-match-history/v1/products/lol/current-summoner/matches?begIndex=0&endIndex=19"

    struct Page: Decodable {
        let games: [Game]
    }

    struct Game: Decodable {
        let gameId: Int64
        let queueId: Int?
        let gameMode: String?
        let mapId: Int?
        let participants: [Participant]?

        var augmentPicks: AugmentPickRecord? {
            let mode = GameMode.classify(queueId: queueId, gameMode: gameMode, mapId: mapId)
            guard mode == .aramMayhem, let participants, participants.count == 1, let me = participants.first
            else { return nil }
            let ids = me.stats.augmentIds
            return ids.isEmpty ? nil : AugmentPickRecord(gameId: gameId, championId: me.championId, augmentIds: ids)
        }
    }

    struct Participant: Decodable {
        let championId: Int
        let stats: Stats
    }

    struct Stats: Decodable {
        let playerAugment1: Int?
        let playerAugment2: Int?
        let playerAugment3: Int?
        let playerAugment4: Int?
        let playerAugment5: Int?
        let playerAugment6: Int?

        /// 0 marks an empty slot.
        var augmentIds: [Int] {
            [playerAugment1, playerAugment2, playerAugment3, playerAugment4, playerAugment5, playerAugment6]
                .compactMap(\.self).filter { $0 > 0 }
        }
    }

    let games: Page
}

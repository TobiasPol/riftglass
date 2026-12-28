import Foundation

/// A player listed in `/lol-gameflow/v1/session` → `gameData.teamOne` / `teamTwo`.
public struct GameflowTeamPlayer: Decodable, Equatable, Sendable {
    public let puuid: String?
    public let championId: Int?
    public let summonerName: String?
    public let riotId: String?

    public init(puuid: String? = nil, championId: Int? = nil, summonerName: String? = nil, riotId: String? = nil) {
        self.puuid = puuid
        self.championId = championId
        self.summonerName = summonerName
        self.riotId = riotId
    }
}

/// `GET /lol-ranked/v1/ranked-stats/{puuid}` (reduced to solo/flex entries).
public struct LCURankedStats: Decodable, Equatable, Sendable {
    public struct QueueEntry: Decodable, Equatable, Sendable {
        public let tier: String?
        public let division: String?
        public let leaguePoints: Int?
        public let wins: Int?
        public let losses: Int?

        public init(
            tier: String? = nil,
            division: String? = nil,
            leaguePoints: Int? = nil,
            wins: Int? = nil,
            losses: Int? = nil
        ) {
            self.tier = tier
            self.division = division
            self.leaguePoints = leaguePoints
            self.wins = wins
            self.losses = losses
        }
    }

    public let queueMap: [String: QueueEntry]?

    public init(queueMap: [String: QueueEntry]? = nil) {
        self.queueMap = queueMap
    }

    public func entry(forQueue key: String) -> QueueEntry? {
        queueMap?[key]
    }
}

public extension LCURequesting {
    func gameflowSession() async throws -> GameflowSession {
        try await get("/lol-gameflow/v1/session")
    }

    func rankedStats(puuid: String) async throws -> LCURankedStats {
        try await get("/lol-ranked/v1/ranked-stats/\(puuid)")
    }
}

import Foundation
import LeagueKit
import os
import StatsKit

extension AppModel {
    /// Preloads all 10 ranks from the LCU at `GameStart`, before the Live Client API responds.
    func preloadGameRanks(client: LCUClient) {
        guard settings.ranksEnabled else { return }
        preloadRanksTask?.cancel()
        let preferredQueue: RankQueue = settings.lastQueue?.isFlex == true ? .flex : .solo
        preloadRanksTask = Task { [weak self] in
            let loaded = await PreloadedRanks.load(from: client, preferredQueue: preferredQueue)
            guard !Task.isCancelled, let self, mode == .inGame, !loaded.isEmpty else { return }
            inGame.adoptPreloadedRanks(loaded)
        }
    }
}

extension InGameCoordinator {
    func adoptPreloadedRanks(_ loaded: [PreloadedPlayerRank]) {
        preloadedRanks = loaded
        if let snapshot {
            applyPreloadedRanks(for: snapshot)
            showBannerIfReady(snapshot)
        }
    }

    func applyPreloadedRanks(for snapshot: LiveGameSnapshot) {
        guard !preloadedRanks.isEmpty else { return }
        for player in snapshot.players {
            let key = player.displayID
            guard ranks[key] == nil else { continue }
            let champId = champSelect.staticData?.champion(key: player.championKey).flatMap { Int($0.key) }
            if let match = preloadedRanks.first(where: { preloaded in
                if let rid = preloaded.riotId, !rid.isEmpty, rid == player.riotId { return true }
                if let name = preloaded.summonerName, !name.isEmpty, name == player.summonerName { return true }
                return preloaded.team == player.team && preloaded.championId != nil && preloaded.championId == champId
            }) {
                ranks[key] = match.rank
            }
        }
    }
}

/// A player's rank preloaded from the LCU at `GameStart`, before the Live Client API responds.
struct PreloadedPlayerRank: Sendable, Equatable {
    let team: String
    let championId: Int?
    let riotId: String?
    let summonerName: String?
    let rank: PlayerRank
}

enum PreloadedRanks {
    private static let logger = Logger(subsystem: "de.polleydigital.riftglass", category: "Ranks")

    static func load(from lcu: LCUClient, preferredQueue: RankQueue) async -> [PreloadedPlayerRank] {
        guard let session = try? await lcu.gameflowSession(), let gameData = session.gameData else {
            return []
        }
        let entries: [(String, GameflowTeamPlayer)] =
            (gameData.teamOne ?? []).map { ("ORDER", $0) }
                + (gameData.teamTwo ?? []).map { ("CHAOS", $0) }
        guard !entries.isEmpty else { return [] }
        let results = await withTaskGroup(of: PreloadedPlayerRank?.self) { group in
            for (team, player) in entries {
                guard let puuid = player.puuid, !puuid.isEmpty, puuid != "0" else { continue }
                group.addTask {
                    guard let stats = try? await lcu.rankedStats(puuid: puuid),
                          let rank = playerRank(from: stats, preferredQueue: preferredQueue)
                    else { return nil }
                    return PreloadedPlayerRank(
                        team: team,
                        championId: player.championId,
                        riotId: player.riotId,
                        summonerName: player.summonerName,
                        rank: rank
                    )
                }
            }
            var loaded: [PreloadedPlayerRank] = []
            for await item in group {
                if let item {
                    loaded.append(item)
                }
            }
            return loaded
        }
        logger.info("Preloaded \(results.count)/\(entries.count) ranks from LCU")
        return results
    }

    static func playerRank(from stats: LCURankedStats, preferredQueue: RankQueue) -> PlayerRank? {
        let primaryKey = preferredQueue == .flex ? "RANKED_FLEX_SR" : "RANKED_SOLO_5x5"
        if let entry = stats.entry(forQueue: primaryKey), let parsed = convert(entry) {
            return parsed
        }
        if preferredQueue == .flex, let solo = stats.entry(forQueue: "RANKED_SOLO_5x5"), let parsed = convert(solo) {
            return parsed
        }
        return nil
    }

    private static func convert(_ entry: LCURankedStats.QueueEntry) -> PlayerRank? {
        guard let tier = entry.tier, !tier.isEmpty,
              tier.uppercased() != "NONE", tier.uppercased() != "UNRANKED"
        else { return nil }
        let roman = ["I": 1, "II": 2, "III": 3, "IV": 4]
        let division = entry.division.flatMap { roman[$0.uppercased()] }
        return PlayerRank(
            tier: tier,
            division: division,
            leaguePoints: entry.leaguePoints,
            wins: entry.wins,
            losses: entry.losses
        )
    }
}

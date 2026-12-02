import DataKit
import Foundation
import LeagueKit
import StatsKit

/// Champion statistics (OP.GG, same answer as the builds) and Riot's champion tips (Data Dragon).
extension ChampSelectCoordinator {
    /// Loads the insight for the champion, lane and queue the builds were loaded for. Runs after the
    /// builds, so it is served from their cached OP.GG answer. Late answers for an old pick are dropped.
    func loadInsight(champion: ChampionRef, role: Role?, queue: GameQueue) {
        // Fun modes borrow ranked statistics for their builds; tier, rank and matchups would mislead.
        let modes: Set<GameMode> = [.summonersRift, .aram, .aramMayhem]
        guard modes.contains(queue.mode), let buildQueue = BuildQueue(queue: queue) else {
            resetInsight()
            return
        }
        let key = "\(champion.id)-\(role?.rawValue ?? "-")-\(buildQueue.rawValue)"
        guard key != insightKey else { return }
        insightKey = key
        insight = nil
        Task { [loader] in
            let value = await loader.insight(champion: champion, role: role, queue: queue, patch: staticData?.version)
            guard key == insightKey else { return }
            insight = value
            if let value {
                prefetchInsightIcons(value)
            }
        }
    }

    /// Drops the insight of a previous pick, lane or queue.
    func resetInsight() {
        insight = nil
        insightKey = nil
    }

    /// Riot's tips for the own champion and every visible enemy. Each champion is read once per app
    /// run (Data Dragon caches the file per patch on disk); a failed read is retried on the next update.
    func loadChampionDetails(_ ids: [Int]) {
        guard let data = staticData else { return }
        for id in Set(ids) where championDetails[id] == nil && !detailRequests.contains(id) {
            guard let champion = data.champion(id) else { continue }
            detailRequests.insert(id)
            Task { [dataDragon, logger] in
                defer { detailRequests.remove(id) }
                do {
                    let detail = try await dataDragon.championDetail(key: champion.id, version: data.version)
                    championDetails[id] = detail
                } catch {
                    logger.notice("Champion tips unavailable: \(String(describing: error), privacy: .public)")
                }
            }
        }
    }

    /// Visible enemies, in pick order.
    var visibleEnemyIds: [Int] {
        session?.enemyPicks.map(\.championId) ?? []
    }

    private func prefetchInsightIcons(_ insight: ChampionInsight) {
        guard let data = staticData else { return }
        icons.prefetch(insight.lateItems.map { dataDragon.itemIconURL($0.itemId, version: data.version) })
        prefetchChampionIcons((insight.counters.beats + insight.counters.beatenBy).map(\.id))
    }
}

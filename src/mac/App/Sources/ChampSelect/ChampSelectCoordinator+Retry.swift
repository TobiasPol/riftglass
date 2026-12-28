import Foundation
import LeagueKit
import StatsKit

struct ManualImports: Equatable {
    let key: String
    var runes = false
    var spells = false
    var items = false
}

/// Repeats what got no answer. Session updates arrive several times a second, so they must not trigger
/// retries themselves; one timer, a little longer than `ResponseCache`'s pause, asks again for all of it.
extension ChampSelectCoordinator {
    private static let retryDelay = Duration.seconds(ResponseCache.failureRetryInterval + 1)

    func scheduleRetry() {
        guard retryTask == nil else { return }
        retryTask = Task {
            try? await Task.sleep(for: Self.retryDelay)
            guard !Task.isCancelled else { return }
            retryTask = nil
            retryFailed()
        }
    }

    /// "Try again": asks OP.GG for the builds without waiting for the pause to end. The ARAM: Mayhem
    /// page keeps its own request budget (`OPGGAugmentProvider`).
    func retryBuilds() {
        Task {
            await loader.forgetFailures()
            reloadFailedBuilds()
        }
    }

    /// Clears disk and in-memory caches and refreshes Data Dragon if the client is connected.
    func clearAllCaches() {
        CacheManager.clearAll()
        icons.clearMemory()
        staticData = nil
        staticDataCheckedAt = nil
        championDetails = [:]
        laneMeta = nil
        laneMetaLoadedAt = nil
        Task { [dataDragon, augmentLoader, loader] in
            await dataDragon.clearMemory()
            await augmentLoader.catalog.clearMemory()
            await loader.forgetFailures()
        }
        if lcu != nil {
            prepare(force: true)
        }
    }

    private func retryFailed() {
        reloadFailedBuilds()
        if briefing.failed {
            briefing.failed = false
            briefing.teamsKey = nil
            if briefing.matchup == nil {
                briefing.matchupKey = nil
            }
        }
        if draft.failed {
            draft.failed = false
            draft.key = nil
        }
        if bench.failed {
            bench.failed = false
            bench.championIds = []
        }
        updateBriefing()
    }

    private func reloadFailedBuilds() {
        guard buildsFailed, !isLoadingBuilds, let championId else { return }
        startLoadingBuilds(for: championId, session: session)
    }

    func syncQueueFromSession(_ session: ChampSelectSession?, newChampion: Int?) {
        guard let queueId = session?.queueId, queueId > 0, queue?.id != queueId else { return }
        let detected = GameQueue(queueId: queueId)
        if settings.lastQueue?.id != queueId {
            settings.lastQueue = detected
        }
        // Fallback when the gameflow session was missed. A new champion loads with it anyway.
        if newChampion == championId {
            setQueue(detected)
        } else {
            queue = detected
        }
    }
}

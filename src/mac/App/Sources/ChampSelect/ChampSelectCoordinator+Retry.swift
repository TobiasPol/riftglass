import Foundation
import StatsKit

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
        Task { await loadBuilds(for: championId, session: session) }
    }
}

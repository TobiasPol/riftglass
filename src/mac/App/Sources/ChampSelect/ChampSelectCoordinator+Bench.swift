import Foundation
import LeagueKit
import StatsKit

/// OP.GG's ARAM statistics for the own champion and the bench.
struct BenchStats {
    /// Champions shown: the own one, then the bench. Empty outside ARAM or with an empty bench.
    var championIds: [Int] = []
    var insights: [Int: ChampionInsight] = [:]
    /// OP.GG did not answer; asked again by `retryFailed`.
    var failed = false

    /// Best win rate first; champions still loading (or without data) keep their order at the end.
    var ranked: [Int] {
        let known = championIds.filter { insights[$0]?.winRate != nil }
            .sorted { (insights[$0]?.winRate ?? 0) > (insights[$1]?.winRate ?? 0) }
        return known + championIds.filter { insights[$0]?.winRate == nil }
    }
}

extension ChampSelectCoordinator {
    /// Loads what is new on the bench. One request after the other, and none after a failure: a bench
    /// has up to ten champions, and each answer is cached for 6 h – with the build, so a champion taken
    /// from the bench shows its build at once.
    func updateBench() {
        let ids = benchCandidates
        guard ids != bench.championIds else { return }
        bench.championIds = ids
        benchTask?.cancel()
        guard !ids.isEmpty else {
            benchTask = nil
            return
        }
        prefetchChampionIcons(ids)
        let queue = effectiveQueue
        benchTask = Task { [loader] in
            for id in ids where bench.insights[id] == nil {
                guard !Task.isCancelled, let champion = championRef(id) else { continue }
                let patch = staticData?.version
                let builds = await loader.load(champion: champion, role: nil, queue: queue, patch: patch)
                guard !Task.isCancelled else { return }
                guard builds != nil else {
                    bench.failed = true
                    scheduleRetry()
                    return
                }
                // Served from the answer just cached.
                let insight = await loader.insight(champion: champion, role: nil, queue: queue, patch: patch)
                guard !Task.isCancelled else { return }
                bench.insights[id] = insight
            }
        }
    }

    private var benchCandidates: [Int] {
        guard settings.draftOptionsEnabled, mode == .aram || mode == .aramMayhem, staticData != nil,
              let session, !session.benchChampionIds.isEmpty
        else { return [] }
        var seen = Set<Int>()
        return ([championId].compactMap(\.self) + session.benchChampionIds).filter { seen.insert($0).inserted }
    }
}

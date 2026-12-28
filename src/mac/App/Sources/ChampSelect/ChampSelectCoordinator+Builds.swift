import Foundation
import LeagueKit
import StatsKit

extension ChampSelectCoordinator {
    var displayedBuilds: [BuildOption] {
        Self.combineBuilds(
            builds,
            matchup: briefing.matchup?.build,
            championKey: championId.flatMap { staticData?.champion($0)?.id },
            role: manualRole ?? role,
            queue: BuildQueue(queue: effectiveQueue)
        )
    }

    static func combineBuilds(
        _ general: [BuildOption],
        matchup: BuildOption?,
        championKey: String?,
        role: Role?,
        queue: BuildQueue?
    ) -> [BuildOption] {
        guard let matchup, let championKey,
              matchup.championKey == championKey,
              matchup.role == role,
              matchup.queue == queue
        else { return general }
        let sameBuild = general.contains { existing in
            existing.runes == matchup.runes
                && existing.itemBlocks == matchup.itemBlocks
                && existing.summonerSpells == matchup.summonerSpells
                && existing.skillOrder == matchup.skillOrder
        }
        return sameBuild ? general : general + [matchup]
    }

    func selectRole(_ newRole: Role) {
        guard mode.hasLanes, newRole != (manualRole ?? role) else { return }
        manualRole = newRole
        role = newRole
        actionState = .idle
        updateBriefing()
        guard let championId else { return }
        builds = []
        resetInsight()
        startLoadingBuilds(for: championId, session: session)
    }

    func startLoadingBuilds(for championId: Int, session: ChampSelectSession?) {
        buildsTask?.cancel()
        buildsGeneration += 1
        let generation = buildsGeneration
        buildsTask = Task {
            await loadBuilds(for: championId, session: session, generation: generation)
        }
    }

    func loadBuilds(for championId: Int, session: ChampSelectSession?, generation: Int? = nil) async {
        let activeGeneration = generation ?? {
            buildsGeneration += 1
            return buildsGeneration
        }()
        isLoadingBuilds = true
        buildsFailed = false
        if staticData?.champion(championId) == nil { // not loaded yet, or a champion of a newer patch
            prepare(force: true)
            await staticDataTask?.value
        }
        guard !Task.isCancelled, activeGeneration == buildsGeneration, championId == self.championId else { return }
        guard let champion = staticData?.champion(championId) else {
            logger.error("Unknown champion \(championId)")
            return markBuildsFailed()
        }
        await fetchAndApplyBuilds(
            championId: championId,
            championKey: champion.id,
            championName: champion.name,
            session: session,
            generation: activeGeneration
        )
    }

    private func fetchAndApplyBuilds(
        championId: Int,
        championKey key: String,
        championName: String,
        session: ChampSelectSession?,
        generation: Int
    ) async {
        let queue = effectiveQueue, chosenManualRole = manualRole
        loadAugments(championId: championId, queue: queue)
        let assigned = session?.localPosition
        let role = await resolvedLoadRole(
            assigned: assigned, manual: chosenManualRole, championName: championName, mode: queue.mode
        )
        guard !Task.isCancelled, generation == buildsGeneration else { return }
        let ref = ChampionRef(id: championId, key: key)
        let loaded = await loader.load(champion: ref, role: role, queue: queue, patch: staticData?.version)
        guard !Task.isCancelled, generation == buildsGeneration,
              championId == self.championId, Role(lcuPosition: assigned) == assignedRole,
              chosenManualRole == manualRole, Self.buildKey(queue) == Self.buildKey(effectiveQueue)
        else { return }
        applyLoadedBuilds(loaded ?? [], championKey: key, role: role)
        if loaded?.isEmpty == false {
            loadInsight(champion: ref, role: role, queue: queue)
        }
        if loaded == nil {
            markBuildsFailed()
        }
    }

    /// No answer from OP.GG or Data Dragon: says so in the panel and tries again in a moment.
    private func markBuildsFailed() {
        isLoadingBuilds = false
        buildsFailed = true
        scheduleRetry()
    }

    private func resolvedLoadRole(
        assigned: String?,
        manual: Role?,
        championName: String,
        mode: GameMode
    ) async -> Role? {
        if mode.hasLanes, let manual {
            return manual
        }
        let needsRates = mode.hasLanes && Role(lcuPosition: assigned) == nil
        let rates = needsRates ? await loadRoleRates() : nil
        return BuildLoader.resolveRole(assigned: assigned, championName: championName, mode: mode, rates: rates)
    }

    private func applyLoadedBuilds(_ loaded: [BuildOption], championKey key: String, role: Role?) {
        self.role = role
        updateBriefing() // the matchup needs the resolved role
        builds = loaded
        isLoadingBuilds = false
        // The remembered build follows champion, queue and lane (a swap keeps the first two).
        if plannedBuild?.championKey != key || plannedBuild?.queue != loaded.first?.queue
            || plannedBuild?.role != loaded.first?.role {
            plannedBuild = loaded.first
        }
        prefetchIcons(for: loaded)
        autoImportIfNeeded()
    }

    func applyAugmentBoard(_ board: AugmentBoard) {
        let own = board.personalised(pickCounts: settings.augmentPicks.pickCounts)
        augmentBoard = own
        lastAugmentBoard = own
    }

    /// The match history can arrive after the board.
    func augmentPicksChanged() {
        if let augmentBoard {
            applyAugmentBoard(augmentBoard)
        }
    }
}

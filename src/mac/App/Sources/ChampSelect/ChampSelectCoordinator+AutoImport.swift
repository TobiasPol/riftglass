import Foundation
import LeagueKit
import StatsKit

extension ChampSelectCoordinator {
    /// Imports the first option automatically once the champion is locked in (not on hover) –
    /// the item set for the detected mode's map, and runes/spells only if the player opted in.
    /// Runs once per game, champion and LCU-assigned lane; ARAM rerolls and bench swaps count as a new pick.
    func autoImportIfNeeded() {
        guard let plan = autoImportPlan() else { return }
        autoImportedKey = plan.key
        let mode = mode.rawValue
        logger.info(
            "Auto import: items=\(plan.items) runes=\(plan.runes) spells=\(plan.spells) mode=\(mode, privacy: .public)"
        )
        runSteps(
            String(localized: "Automatic: \(plan.label)"),
            build: plan.build,
            runes: plan.runes,
            spells: plan.spells,
            items: plan.items,
            isAutomatic: true
        )
    }

    struct AutoImportPlan {
        let key: String
        let build: BuildOption
        let runes: Bool
        let spells: Bool
        let items: Bool

        var label: String {
            let runesAndSpells: String? = switch (runes, spells) {
            case (true, true): String(localized: "Runes & spells")
            case (true, false): String(localized: "Runes")
            case (false, true): String(localized: "Spells")
            case (false, false): nil
            }
            return [items ? String(localized: "Item set") : nil, runesAndSpells]
                .compactMap(\.self).joined(separator: ", ")
        }
    }

    func autoImportPlan() -> AutoImportPlan? {
        guard let session, let championId, !isLoadingBuilds,
              manualRole == nil, // browsing another lane tab must not overwrite the locked-in build
              session.localPlayer?.championId == championId, // locked in, not just hovered
              let first = builds.first
        else { return nil }
        // Per LCU-assigned lane: only a real swap triggers another import.
        let key = "\(session.gameId ?? 0)-\(championId)-\(assignedRole?.rawValue ?? "none")"
        guard autoImportedKey != key else { return nil }
        let manualKey = "\(session.gameId ?? 0)-\(championId)"
        let done = manualImports?.key == manualKey ? manualImports : nil
        let itemBuild = builds.first { !$0.itemBlocks.isEmpty }
        let items = settings.autoImportItemSet && mode.itemSetMapId != nil && itemBuild != nil
            && done?.items != true
        let runes = settings.autoImportRunes && mode.usesRunePages && done?.runes != true
        let spells = settings.autoImportRunes && first.validSpells != nil && done?.spells != true
        guard items || runes || spells else { return nil }
        // Item set from the first option with items; runes/spells from the first option. When both
        // are wanted and differ, the first option wins (OP.GG's build carries both).
        let build = (runes || spells) ? first : (itemBuild ?? first)
        let importItems = items && !build.itemBlocks.isEmpty
        guard importItems || runes || spells else { return nil }
        return AutoImportPlan(key: key, build: build, runes: runes, spells: spells, items: importItems)
    }

    /// Optional card, loaded independently so a slow OP.GG answer never delays builds or auto import.
    func loadAugments(championId: Int, queue: GameQueue) {
        guard queue.mode == .aramMayhem else { return }
        augmentsTask?.cancel()
        augmentsTask = Task { [augmentLoader] in
            do {
                let board = try await augmentLoader.board(championId: championId)
                guard !Task.isCancelled, championId == self.championId, queue.mode == mode else { return }
                applyAugmentBoard(board)
                icons.prefetch(board.iconURLs)
            } catch {
                logger.notice("OP.GG augments unavailable: \(String(describing: error), privacy: .public)")
            }
        }
    }
}

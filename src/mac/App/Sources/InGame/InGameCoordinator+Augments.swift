import AppKit
import LeagueKit
import os
import OverlayKit

/// What ⌥A last did to the augment overlay (reset every game).
enum AugmentOverride: String, Equatable {
    /// Shown for a while after a choice came up (`AugmentPickTracker.isListDue`).
    case auto
    /// Hidden by the player for the rest of the game, until ⌥A again.
    case hidden
    /// Shown by the player, until ⌥A again or until the choice that was open is over.
    case pinned
}

/// ARAM: Mayhem augment overlay: the champion's best augments per rarity (OP.GG tier list), shown left of League's
/// selection cards while an augment choice is likely open. The offered cards are never read (no screen capture);
/// timing comes from the player's own level and death state (`AugmentPickTracker`). ⌥A toggles it.
extension InGameCoordinator {
    /// Left of the selection cards: on the live 21:9 screenshots they span ±0.49 × height around the
    /// middle, centred 42 % below the top edge. The top centre is no option – the cards start at 18 %.
    static let augmentAnchor = cardSide(.left)

    /// Beside League's selection cards (augments, stat anvils).
    static func cardSide(_ side: OverlaySide) -> OverlayPanel.Anchor {
        .besideCentre(
            side, clearHalfWidth: AugmentLayout.clearHalfWidth, gap: AugmentLayout.gap, centreY: 0.42
        )
    }

    static let augmentLog = Logger(subsystem: "de.polleydigital.riftglass", category: "Augments")

    func resetAugments() {
        augmentTask?.cancel()
        augmentTask = nil
        augmentBoard = nil
        augmentLoadFailures = 0
        augmentTracker = AugmentPickTracker()
        augmentPrompt = nil
        augmentOverride = .auto
        hideAugments()
    }

    func updateAugmentOverlay(_ snapshot: LiveGameSnapshot) {
        guard queue?.mode == .aramMayhem, let active = snapshot.activePlayer, let me = snapshot.me else {
            augmentPrompt = nil
            return hideAugments()
        }
        loadAugmentBoardIfNeeded(championKey: me.championKey)
        guard snapshot.stats.gameTime > 0 else { return }
        // The tracker sees every snapshot, also while the overlay is off or another app is in front.
        let prompt = augmentTracker.update(
            level: active.level,
            isDead: me.isDead ?? false,
            gameTime: snapshot.stats.gameTime
        )
        // ⌥A hides the list until the next choice – also one reached while the window stays open.
        if let prompt, augmentOverride == .hidden, prompt.available > augmentPrompt?.available ?? 0 {
            augmentOverride = .auto
        }
        // Brought back during a choice (e.g. after a click on a Stat Anvil): over when the choice is.
        if prompt == nil, augmentPrompt != nil, augmentOverride == .pinned {
            augmentOverride = .auto
        }
        if prompt != augmentPrompt {
            let time = Int(snapshot.stats.gameTime), dead = me.isDead ?? false
            Self.augmentLog.notice(
                "Prompt \(Self.describe(prompt), privacy: .public) at t=\(time)s level=\(active.level) dead=\(dead)"
            )
        }
        augmentPrompt = prompt
        refreshAugmentOverlay()
    }

    /// ⌥A: hides a visible overlay until the next choice, shows a hidden one (also without a pending
    /// choice) until ⌥A again.
    func toggleAugmentOverlay() {
        guard settings.augmentOverlayEnabled, queue?.mode == .aramMayhem else { return }
        augmentOverride = augmentPanel?.isVisible == true ? .hidden : .pinned
        let state = augmentOverride.rawValue
        Self.augmentLog.notice("⌥A → \(state, privacy: .public)")
        refreshAugmentOverlay()
    }

    /// Shows or hides the panel for the current prompt without advancing the tracker (app switches,
    /// Tab); the prompt itself survives while the panel is hidden.
    func refreshAugmentOverlay() {
        let gameInFront = NSWorkspace.shared.frontmostApplication?.bundleIdentifier == LeagueBundleID.game
        let wanted = switch augmentOverride {
        case .auto: augmentPrompt != nil && augmentTracker.isListDue
        case .hidden: false
        case .pinned: true
        }
        guard settings.augmentOverlayEnabled, wanted, gameInFront, !isTabHeld, augmentBoard?.isEmpty == false
        else { return hideAugments() }
        let content = AugmentPanelContent(
            prompt: augmentPrompt,
            pinned: augmentOverride == .pinned,
            shortcutLabel: settings.toggleShortcutLabel
        )
        guard content != shownAugmentContent || augmentPanel?.isVisible != true else { return }
        shownAugmentContent = content
        adaptAugmentBoard()
        guard let board = augmentBoard else { return }
        let screen = gameScreen()
        let view = AugmentOverlayView(
            layout: .make(board: board, screen: screen?.frame.size ?? CGSize(width: 1920, height: 1080)),
            prompt: content.prompt,
            icons: champSelect.icons,
            shortcutLabel: content.shortcutLabel
        )
        if let augmentPanel {
            augmentPanel.update(rootView: view)
        } else {
            augmentPanel = OverlayPanel(rootView: view)
        }
        augmentPanel?.present(on: screen, anchor: Self.augmentAnchor)
        if let augmentPanel {
            let frame = NSStringFromRect(augmentPanel.frame), screenFrame = NSStringFromRect(screen?.frame ?? .zero)
            Self.augmentLog.notice("""
            Panel shown \(Self.describe(content.prompt), privacy: .public) \
            frame=\(frame, privacy: .public) screen=\(screenFrame, privacy: .public)
            """)
        }
        hideSkills() // the pill would sit on League's card tooltip
        watchCardClicks()
    }

    /// The game reports no picks, so the player's own click on a card ends the list. Listening starts
    /// with the list and stops with it.
    private func watchCardClicks() {
        guard augmentPrompt != nil else { return cardClicks.stop() }
        let shownAt = ContinuousClock.now
        cardClicks.start { [weak self] point in
            self?.handleClick(at: point, age: shownAt.duration(to: .now))
        }
    }

    private func handleClick(at point: CGPoint, age: Duration) {
        guard let screen = gameScreen() else { return }
        // Brought back with ⌥A: the player is looking at the cards, so every click counts.
        let isSettled = augmentOverride == .pinned || age > AugmentLayout.clickGrace
        switch isSettled ? AugmentLayout.clickTarget(point, screen: screen.frame) : nil {
        case .card:
            augmentTracker.cardClicked()
            if augmentOverride == .pinned {
                augmentOverride = .auto
            }
            let due = augmentTracker.isListDue
            Self.augmentLog.notice("Card clicked, list stays: \(due)")
            refreshAugmentOverlay()
        case .reroll:
            augmentTracker.cardRerolled()
            Self.augmentLog.notice("Card rerolled after \(age.components.seconds) s")
        case nil:
            // Debug level: shown while a log stream runs, never written to disk.
            let position = AugmentLayout.cardPosition(of: point, screen: screen.frame)
            let place = String(format: "x=%.2f y=%.2f", position.x, position.y), seconds = age.components.seconds
            Self.augmentLog.debug("Click ignored \(place, privacy: .public) after \(seconds) s")
        }
    }

    func hideAugments() {
        shownAugmentContent = nil
        cardClicks.stop()
        guard augmentPanel?.isVisible == true else { return }
        augmentPanel?.dismiss()
        let state = augmentOverride.rawValue, tab = isTabHeld
        Self.augmentLog.notice("Panel hidden (override=\(state, privacy: .public), tab=\(tab))")
        if let snapshot {
            updateSkillOverlay(snapshot)
        }
    }

    private static func describe(_ prompt: AugmentPickPrompt?) -> String {
        prompt.map { "pick \($0.pick)/\($0.total) available=\($0.available)" } ?? "none"
    }

    private func adoptAugmentBoard(_ board: AugmentBoard) {
        augmentBoard = board
        adaptAugmentBoard()
    }

    /// Fits the order within OP.GG's tiers to the items the player has now. Runs when a list comes up,
    /// not with every snapshot – rows must not jump while the player reads them.
    func adaptAugmentBoard() {
        guard let board = augmentBoard else { return }
        var focus: BuildFocus?
        if let me = snapshot?.me, let data = champSelect.staticData {
            let plan = itemPlan(for: me)
            focus = BuildFocus.make(owned: me.items.map(\.itemID), planned: plan?.required ?? [], data: data)
        }
        let own = board.personalised(pickCounts: settings.augmentPicks.pickCounts, focus: focus)
        augmentBoard = own
        let traits = focus?.traits.map(\.rawValue).sorted() ?? []
        let marked = own.columns.map { $0.entries.count { $0.fit != .none } }
        Self.augmentLog.notice("Adapted to \(traits, privacy: .public), marked \(marked, privacy: .public)")
    }

    /// After this many failed loads the game goes on without the list. Only a load that got no answer
    /// (offline) leads to another request – `OPGGAugmentProvider` does not repeat answered failures.
    static let maxAugmentLoadFailures = 3

    /// Once per game. Needs Data Dragon for the numeric champion ID; retried on the next snapshot
    /// until static data is there.
    private func loadAugmentBoardIfNeeded(championKey: String) {
        guard augmentBoard == nil, augmentTask == nil, augmentLoadFailures < Self.maxAugmentLoadFailures,
              let championId = champSelect.staticData?.champion(key: championKey).flatMap({ Int($0.key) })
        else { return }
        if let board = champSelect.lastAugmentBoard, board.championId == championId {
            Self.augmentLog.notice("Board from champ select: \(board.columns.map(\.entries.count), privacy: .public)")
            adoptAugmentBoard(board)
            return
        }
        let retryDelay = Duration.seconds(30 * (augmentLoadFailures + 1))
        augmentTask = Task { [weak self, loader = champSelect.augmentLoader] in
            let board: AugmentBoard?
            do {
                board = try await loader.board(championId: championId)
            } catch {
                Self.augmentLog.error("Board load failed: \(String(describing: error), privacy: .public)")
                board = nil
            }
            if let board {
                Self.augmentLog
                    .notice("Board loaded for \(championId): \(board.columns.map(\.entries.count), privacy: .public)")
            } else {
                try? await Task.sleep(for: retryDelay) // OP.GG failed: retry later, not every second
            }
            guard !Task.isCancelled, let self else { return }
            if let board {
                adoptAugmentBoard(board)
                champSelect.icons.prefetch(board.iconURLs)
                refreshAugmentOverlay()
            } else {
                augmentLoadFailures += 1
                augmentTask = nil
            }
        }
    }
}

/// What the augment panel shows; the panel is only rebuilt when this changes.
struct AugmentPanelContent: Equatable {
    let prompt: AugmentPickPrompt?
    let pinned: Bool
    let shortcutLabel: String
}

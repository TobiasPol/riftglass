import AppKit
import LeagueKit
import os
import OverlayKit
import SwiftUI

/// What ⌥A last did to the augment overlay (reset every game).
enum AugmentOverride: String, Equatable {
    /// Shown for a while after a choice came up (`AugmentPickTracker.isListDue`).
    case auto
    /// Hidden by the player for the rest of the game, until ⌥A again.
    case hidden
    /// Shown by the player, until ⌥A again or until the choice that was open is over.
    case pinned
}

/// ARAM: Mayhem augment overlay: highlights the 3 offered cards directly via single-shot
/// `ScreenCaptureKit` + `Vision` OCR when permitted, or falls back to a compact side list.
extension InGameCoordinator {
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
        cardScanTask?.cancel()
        cardScanTask = nil
        recognizedOffer = nil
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
        guard snapshot.stats.gameTime > 0 || active.level >= 3 else { return }
        let prompt = augmentTracker.update(
            level: active.level,
            isDead: me.isDead ?? false,
            gameTime: snapshot.stats.gameTime
        )
        if let prompt, augmentOverride == .hidden, prompt.available > augmentPrompt?.available ?? 0 {
            augmentOverride = .auto
        }
        if prompt == nil, augmentPrompt != nil, augmentOverride == .pinned {
            augmentOverride = .auto
        }
        if prompt != augmentPrompt {
            let time = Int(snapshot.stats.gameTime), dead = me.isDead ?? false
            Self.augmentLog.notice(
                "Prompt \(Self.describe(prompt), privacy: .public) at t=\(time)s level=\(active.level) dead=\(dead)"
            )
            if prompt == nil {
                stopCardScan()
            }
        }
        augmentPrompt = prompt
        refreshAugmentOverlay()
    }

    /// ⌥A: hides a visible overlay until the next choice, or pins the full side list.
    func toggleAugmentOverlay() {
        guard settings.augmentOverlayEnabled, queue?.mode == .aramMayhem else { return }
        augmentOverride = augmentPanel?.isVisible == true ? .hidden : .pinned
        let state = augmentOverride.rawValue
        Self.augmentLog.notice("⌥A → \(state, privacy: .public)")
        refreshAugmentOverlay()
    }

    func refreshAugmentOverlay() {
        let gameInFront = NSWorkspace.shared.frontmostApplication?.bundleIdentifier == LeagueBundleID.game
        let wanted = switch augmentOverride {
        case .auto: augmentPrompt != nil && augmentTracker.isListDue
        case .hidden: false
        case .pinned: true
        }
        guard settings.augmentOverlayEnabled, wanted, gameInFront, !isTabHeld, augmentBoard?.isEmpty == false
        else { return hideAugments() }
        if augmentOverride != .pinned, recognizedOffer == nil, cardScanTask == nil, augmentPrompt != nil {
            startCardScanIfEligible()
        }
        let activeOffer = augmentOverride == .pinned ? nil : recognizedOffer
        let content = AugmentPanelContent(
            prompt: augmentPrompt,
            pinned: augmentOverride == .pinned,
            shortcutLabel: settings.toggleShortcutLabel,
            offer: activeOffer
        )
        guard content != shownAugmentContent || augmentPanel?.isVisible != true else { return }
        shownAugmentContent = content
        adaptAugmentBoard()
        guard let board = augmentBoard else { return }
        presentAugmentPanel(board: board, content: content)
        finishBanner()
        hideSkills()
        hideShopReady()
        watchCardClicks()
    }

    private func presentAugmentPanel(board: AugmentBoard, content: AugmentPanelContent) {
        let bounds = gameBounds()
        let screenSize = bounds.isEmpty ? CGSize(width: 1920, height: 1080) : bounds.size
        let view: AnyView
        let anchor: OverlayPanel.Anchor
        if let offer = content.offer {
            view = AnyView(AugmentCardOverlayView(
                offer: offer,
                cardBandWidth: screenSize.height * AugmentLayout.clearHalfWidth * 2,
                icons: champSelect.icons,
                shortcutLabel: content.shortcutLabel
            ))
            anchor = .cardHeaderBar(clearHalfWidth: AugmentLayout.clearHalfWidth, topFraction: 0.175)
        } else {
            view = AnyView(AugmentOverlayView(
                layout: .make(board: board, screen: screenSize),
                prompt: content.prompt,
                icons: champSelect.icons,
                shortcutLabel: content.shortcutLabel
            ))
            anchor = Self.augmentAnchor
        }
        if let augmentPanel {
            augmentPanel.update(rootView: view)
        } else {
            augmentPanel = OverlayPanel(rootView: view)
        }
        augmentPanel?.present(in: bounds, anchor: anchor)
    }

    func hideAugments() {
        shownAugmentContent = nil
        cardClicks.stop()
        guard augmentPanel?.isVisible == true else { return }
        augmentPanel?.dismiss()
        if let snapshot {
            updateSkillOverlay(snapshot)
            updateShopReadyOverlay(snapshot)
        }
    }

    private static func describe(_ prompt: AugmentPickPrompt?) -> String {
        prompt.map { "pick \($0.pick)/\($0.total) available=\($0.available)" } ?? "none"
    }

    private func adoptAugmentBoard(_ board: AugmentBoard) {
        augmentBoard = board
        adaptAugmentBoard()
    }

    func adaptAugmentBoard() {
        guard let board = augmentBoard else { return }
        var focus: BuildFocus?
        if let me = snapshot?.me, let data = champSelect.staticData {
            let plan = itemPlan(for: me)
            focus = BuildFocus.make(owned: me.items.map(\.itemID), planned: plan?.required ?? [], data: data)
        }
        augmentBoard = board.personalised(pickCounts: settings.augmentPicks.pickCounts, focus: focus)
    }

    static let maxAugmentLoadFailures = 3

    private func loadAugmentBoardIfNeeded(championKey: String) {
        guard augmentBoard == nil, augmentTask == nil, augmentLoadFailures < Self.maxAugmentLoadFailures,
              let championId = champSelect.staticData?.champion(key: championKey).flatMap({ Int($0.key) })
        else { return }
        if let board = champSelect.lastAugmentBoard, board.championId == championId {
            return adoptAugmentBoard(board)
        }
        let retryDelay = Duration.seconds(30 * (augmentLoadFailures + 1))
        augmentTask = Task { [weak self, loader = champSelect.augmentLoader] in
            let board = try? await loader.board(championId: championId)
            if board == nil {
                try? await Task.sleep(for: retryDelay)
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
    let offer: RecognizedAugmentOffer?
}

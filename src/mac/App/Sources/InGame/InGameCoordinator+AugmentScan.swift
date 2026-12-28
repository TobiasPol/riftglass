import AppKit
import LeagueKit
import OverlayKit

/// Live single-shot OCR scanning and card/reroll click handling for ARAM: Mayhem augment offers.
extension InGameCoordinator {
    func startCardScanIfEligible() {
        stopCardScan()
        adaptAugmentBoard()
        guard settings.augmentCardScanEnabled else { return }
        guard ScreenCapture.hasPermission else {
            Self.augmentLog.info("Card OCR skipped: Screen Recording permission not granted")
            return
        }
        guard augmentOverride != .pinned, let board = augmentBoard, !board.isEmpty,
              let gamePID = NSRunningApplication.runningApplications(
                  withBundleIdentifier: LeagueBundleID.game
              ).first?.processIdentifier
        else { return }
        cardScanTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(450))
            for attempt in 0 ..< 4 {
                guard !Task.isCancelled, let self, augmentPrompt != nil, augmentOverride != .pinned else { return }
                if let offer = await AugmentCardScanner.scan(gamePID: gamePID, board: board) {
                    guard !Task.isCancelled else { return }
                    recognizedOffer = offer
                    refreshAugmentOverlay()
                    return
                }
                if attempt < 3 {
                    try? await Task.sleep(for: .milliseconds(800))
                }
            }
        }
    }

    func stopCardScan() {
        cardScanTask?.cancel()
        cardScanTask = nil
        recognizedOffer = nil
    }

    func watchCardClicks() {
        guard augmentPrompt != nil else { return cardClicks.stop() }
        let shownAt = ContinuousClock.now
        cardClicks.start { [weak self] point in
            self?.handleClick(at: point, age: shownAt.duration(to: .now))
        }
    }

    private func handleClick(at point: CGPoint, age: Duration) {
        let bounds = gameBounds()
        guard !bounds.isEmpty else { return }
        let isSettled = augmentOverride == .pinned || age > AugmentLayout.clickGrace
        switch isSettled ? AugmentLayout.clickTarget(point, screen: bounds) : nil {
        case .card:
            stopCardScan()
            augmentTracker.cardClicked()
            if augmentOverride == .pinned {
                augmentOverride = .auto
            }
            refreshAugmentOverlay()
        case .reroll:
            augmentTracker.cardRerolled()
            startCardScanIfEligible()
            refreshAugmentOverlay()
        case nil:
            break
        }
    }
}

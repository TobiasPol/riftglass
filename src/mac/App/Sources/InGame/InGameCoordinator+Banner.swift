import AppKit
import LeagueKit
import OverlayKit

/// Rank banner shown briefly during loading screen / early game, paused cleanly across Cmd+Tab.
/// Never collides with augment selection cards.
extension InGameCoordinator {
    /// Centred horizontal banner clears loading screen artwork cleanly on both 16:9 and 21:9.
    private var bannerAnchor: OverlayPanel.Anchor {
        .topFraction(0.08)
    }

    func resetBanner() {
        bannerDismissTask?.cancel()
        bannerDismissTask = nil
        bannerVisibleSince = nil
        bannerRemaining = 20
        bannerDone = false
        firstSnapshotAt = nil
        bannerPanel?.dismiss()
    }

    func finishBanner() {
        bannerDone = true
        bannerDismissTask?.cancel()
        bannerDismissTask = nil
        bannerVisibleSince = nil
        bannerPanel?.dismiss()
    }

    func showBannerIfReady(_ snapshot: LiveGameSnapshot) {
        if queue?.mode == .aramMayhem, snapshot.stats.gameTime > 0 || augmentPrompt != nil {
            return finishBanner()
        }
        guard !bannerDone, bannerVisibleSince == nil, bannerRemaining > 0,
              !isTabHeld, augmentPrompt == nil, augmentPanel?.isVisible != true,
              settings.ranksEnabled, !ranks.isEmpty || settings.effectiveRegion != nil,
              snapshot.players.count > 1, snapshot.players.contains(where: { $0.isBot != true }),
              snapshot.stats.gameTime < 90,
              NSWorkspace.shared.frontmostApplication?.bundleIdentifier == LeagueBundleID.game
        else { return }
        let waitedLongEnough = firstSnapshotAt.map { Date().timeIntervalSince($0) >= 4 } ?? false
        guard !ranks.isEmpty || waitedLongEnough else { return }
        hideShopReady()
        showBanner()
    }

    /// Shows the ranks of all players for the remaining banner duration.
    private func showBanner() {
        guard NSWorkspace.shared.frontmostApplication?.bundleIdentifier == LeagueBundleID.game else { return }
        let view = RanksBannerView(coordinator: self, stacked: false)
        if let bannerPanel {
            bannerPanel.update(rootView: view)
        } else {
            bannerPanel = OverlayPanel(rootView: view)
        }
        bannerPanel?.present(in: gameBounds(), anchor: bannerAnchor)
        bannerVisibleSince = Date()
        bannerDismissTask?.cancel()
        let remaining = bannerRemaining
        bannerDismissTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(remaining))
            guard !Task.isCancelled else { return }
            self?.finishBanner()
        }
    }

    func pauseBanner() {
        bannerDismissTask?.cancel()
        bannerDismissTask = nil
        if let since = bannerVisibleSince {
            bannerRemaining = max(0, bannerRemaining - Date().timeIntervalSince(since))
            bannerVisibleSince = nil
            if bannerRemaining <= 0 {
                bannerDone = true
            }
        }
        bannerPanel?.dismiss()
    }
}

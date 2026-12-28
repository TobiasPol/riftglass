import LeagueKit
import OverlayKit

/// Tab overlay presentation (including ultrawide right-wing placement) and live settings updates.
extension InGameCoordinator {
    func setTabHeld(_ held: Bool) {
        isTabHeld = held
        if held {
            finishBanner()
            hideSkills()
            hideShopReady()
        }
        refreshAugmentOverlay() // the Tab panel lists the augments itself and would overlap
        guard held, let snapshot else {
            tabPanel?.dismiss()
            lastTabLayoutKey = nil
            if let snapshot {
                updateSkillOverlay(snapshot)
                updateShopReadyOverlay(snapshot)
            }
            return
        }
        adaptAugmentBoard()
        presentTabPanel(for: snapshot)
    }

    private func presentTabPanel(for snapshot: LiveGameSnapshot) {
        let bounds = gameBounds()
        let isUltrawide = bounds.width / max(bounds.height, 1) >= 2.0
        let view = TabOverlayView(coordinator: self, compactSide: isUltrawide)
        if let tabPanel {
            tabPanel.update(rootView: view)
        } else {
            tabPanel = OverlayPanel(rootView: view)
        }
        lastTabLayoutKey = tabLayoutKey(for: snapshot, isUltrawide: isUltrawide)
        let anchor: OverlayPanel.Anchor = isUltrawide
            ? .besideCentre(.right, clearHalfWidth: 0.44, gap: 20, centreY: 0.50)
            : .top(60)
        tabPanel?.present(in: bounds, anchor: anchor)
    }

    func refreshTabLayoutIfChanged(_ snapshot: LiveGameSnapshot) {
        guard isTabHeld else { return }
        let bounds = gameBounds()
        let isUltrawide = bounds.width / max(bounds.height, 1) >= 2.0
        let key = tabLayoutKey(for: snapshot, isUltrawide: isUltrawide)
        guard key != lastTabLayoutKey else { return }
        presentTabPanel(for: snapshot)
    }

    private func tabLayoutKey(for snapshot: LiveGameSnapshot, isUltrawide: Bool) -> String {
        let timersCount = settings.objectiveTimersEnabled
            ? ObjectiveTimerTracker.activeTimers(
                from: snapshot.events,
                players: snapshot.players,
                at: snapshot.stats.gameTime
            ).count
            : 0
        let hasAugments = augmentBoard?.isEmpty == false
        return "\(snapshot.players.count)-\(timersCount > 0)-\(hasAugments)-\(isUltrawide)"
    }

    func applySettingsChanged() {
        guard isRunning else { return }
        if !settings.tabOverlayEnabled, isTabHeld {
            setTabHeld(false)
        }
        if !settings.augmentCardScanEnabled {
            cardScanTask?.cancel()
            cardScanTask = nil
            recognizedOffer = nil
        }
        if !settings.skillOverlayEnabled {
            hideSkills()
        } else if let snapshot {
            updateSkillOverlay(snapshot)
        }
        if !settings.shopReadyHintEnabled {
            hideShopReady()
        } else if let snapshot {
            updateShopReadyOverlay(snapshot)
        }
        refreshAugmentOverlay()
        if !settings.ranksEnabled {
            finishBanner()
        } else if let snapshot {
            queryRanksIfNeeded(for: snapshot)
            showBannerIfReady(snapshot)
        }
    }
}

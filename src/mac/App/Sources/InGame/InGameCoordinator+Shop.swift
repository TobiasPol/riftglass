import AppKit
import LeagueKit
import OverlayKit

/// Compact fountain pill: shown while dead / in the fountain when the next planned item can be bought.
extension InGameCoordinator {
    func resetShopReady() {
        shopWasDead = false
        shopRespawnedAt = nil
        hideShopReady()
    }

    func hideShopReady() {
        shownShopItemID = nil
        shopPanel?.dismiss()
    }

    func updateShopReadyOverlay(_ snapshot: LiveGameSnapshot) {
        guard settings.shopReadyHintEnabled,
              !isTabHeld,
              augmentPanel?.isVisible != true,
              skillPanel?.isVisible != true,
              bannerPanel?.isVisible != true,
              NSWorkspace.shared.frontmostApplication?.bundleIdentifier == LeagueBundleID.game,
              let me = snapshot.me,
              let active = snapshot.activePlayer
        else { return hideShopReady() }

        let isDead = me.isDead ?? false
        if shopWasDead, !isDead {
            shopRespawnedAt = snapshot.stats.gameTime
        }
        shopWasDead = isDead
        guard isInFountainWindow(isDead: isDead, gameTime: snapshot.stats.gameTime),
              let plan = itemPlan(for: me),
              let itemID = InGameAnalysis.nextItem(owned: me.items, plan: plan),
              let data = champSelect.staticData,
              let name = data.itemsById[itemID]?.name,
              InGameAnalysis.goldNeeded(
                  for: itemID,
                  currentGold: active.currentGold,
                  owned: me.items,
                  prices: data.itemPrices,
                  recipes: data.itemRecipes
              ) == 0
        else { return hideShopReady() }
        presentShopReady(itemID: itemID, name: name, version: data.version)
    }

    private func isInFountainWindow(isDead: Bool, gameTime: Double) -> Bool {
        isDead
            || (gameTime > 0 && gameTime < 45)
            || shopRespawnedAt.map { gameTime - $0 < 12 } == true
    }

    private func presentShopReady(itemID: Int, name: String, version: String) {
        guard shownShopItemID != itemID || shopPanel?.isVisible != true else { return }
        shownShopItemID = itemID
        let view = ShopReadyOverlayView(
            itemName: name,
            iconURL: champSelect.dataDragon.itemIconURL(itemID, version: version),
            icons: champSelect.icons
        )
        if let shopPanel {
            shopPanel.update(rootView: view)
        } else {
            shopPanel = OverlayPanel(rootView: view)
        }
        shopPanel?.present(in: gameBounds(), anchor: .bottomFraction(settings.skillOverlayOffset))
    }
}

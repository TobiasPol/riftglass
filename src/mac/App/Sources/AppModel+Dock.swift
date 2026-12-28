import LeagueKit
import OverlayKit

/// Docked companion panel placement and collapse state management.
extension AppModel {
    func toggleCollapsed() {
        if isPanelEffectivelyCollapsed {
            settings.panelCollapsed = false
            expandedOverrideForMode = mode
        } else {
            settings.panelCollapsed = true
            expandedOverrideForMode = nil
        }
        updateDockState()
    }

    func flipDockEdge() {
        let current = dockPlacement?.edge ?? .right
        settings.panelDockEdge = current == .right ? .left : .right
        updateDockState()
    }

    func updateDockSettings() {
        if !settings.companionAlwaysDocked, mode != .champSelect {
            expandedOverrideForMode = nil
        }
        updateDockState()
    }

    func updateDockState() {
        guard let pid = machine.processes.clientUxPID, shouldDock(in: mode) else {
            dock?.stop()
            dockPlacement = nil
            isPanelEffectivelyCollapsed = false
            return
        }
        ensureDock()
        guard let dock else { return }
        dock.preferredEdge = settings.panelDockEdge
        dock.isCollapsed = settings.panelCollapsed
        dock.autoCollapseOnOverlap = (mode != .champSelect) && (expandedOverrideForMode != mode)
        dock.start(clientPID: pid)
        if let placement = dock.placement {
            dockPlacement = placement
            isPanelEffectivelyCollapsed = placement.frame.width <= 40
        }
    }

    func shouldDock(in mode: AppMode) -> Bool {
        switch mode {
        case .champSelect: true
        case .client, .postGame: settings.companionAlwaysDocked
        case .dormant, .inGame: false
        }
    }

    private func ensureDock() {
        guard dock == nil else { return }
        let panel = ChampSelectPanel(rootView: CompanionPanelView(model: self))
        let controller = ClientDockController(panel: panel)
        controller.onPlacementChange = { [weak self] placement in
            self?.dockPlacement = placement
            self?.isPanelEffectivelyCollapsed = placement.frame.width <= 40
        }
        self.panel = panel
        dock = controller
    }
}

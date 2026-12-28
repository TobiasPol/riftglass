import AppKit
import os

/// Keeps a panel docked to the League client window.
///
/// Uses `AXWindowObserver` when Accessibility is granted for real-time tracking, drag-boosted
/// polling (30 Hz while dragging League) as a smooth fallback, and a calm 1 Hz safety timer only
/// while active. Visibility follows Z-order occlusion so multi-monitor setups keep the panel visible.
@MainActor
public final class ClientDockController {
    private let panel: NSPanel
    private let expandedWidth: CGFloat
    private let collapsedWidth: CGFloat
    private var clientPID: pid_t?
    private let axObserver = AXWindowObserver()
    private nonisolated(unsafe) var fallbackTimer: Timer?
    private nonisolated(unsafe) var dragTimer: Timer?
    private nonisolated(unsafe) var settleWorkItem: DispatchWorkItem?
    private nonisolated(unsafe) var dragMonitor: Any?
    private nonisolated(unsafe) var workspaceObservers: [NSObjectProtocol] = []
    private nonisolated(unsafe) var appObserver: NSObjectProtocol?
    private var lastPlacement: DockPlacement?
    private let logger = Logger(subsystem: "de.polleydigital.riftglass", category: "ClientDock")

    public var preferredEdge: DockEdge = .auto {
        didSet { if oldValue != preferredEdge, isActive { update() } }
    }

    public var isCollapsed = false {
        didSet { if oldValue != isCollapsed, isActive { update() } }
    }

    /// When true (e.g. Lobby / Post-Game), automatically collapses on narrow screens where the
    /// expanded panel would overlap the League client window.
    public var autoCollapseOnOverlap = false {
        didSet { if oldValue != autoCollapseOnOverlap, isActive { update() } }
    }

    public private(set) var placement: DockPlacement?
    public var onPlacementChange: ((DockPlacement) -> Void)?

    public init(panel: NSPanel, expandedWidth: CGFloat = 340, collapsedWidth: CGFloat = 34) {
        self.panel = panel
        self.expandedWidth = expandedWidth
        self.collapsedWidth = collapsedWidth
    }

    deinit {
        fallbackTimer?.invalidate()
        dragTimer?.invalidate()
        settleWorkItem?.cancel()
        if let dragMonitor {
            NSEvent.removeMonitor(dragMonitor)
        }
        for observer in workspaceObservers {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
        if let appObserver {
            NotificationCenter.default.removeObserver(appObserver)
        }
    }

    public var isActive: Bool {
        fallbackTimer != nil
    }

    /// Starts docking to the window owned by `clientPID` (the `LeagueClientUx` process).
    public func start(clientPID: pid_t) {
        if self.clientPID != clientPID {
            stopObserversOnly()
            self.clientPID = clientPID
        }
        guard fallbackTimer == nil else { return update() }
        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.update() }
        }
        timer.tolerance = 0.2
        RunLoop.main.add(timer, forMode: .common)
        fallbackTimer = timer
        axObserver.start(pid: clientPID) { [weak self] in self?.update() }
        installObservers()
        update()
    }

    public func stop() {
        stopObserversOnly()
        clientPID = nil
        lastPlacement = nil
        placement = nil
        panel.orderOut(nil)
    }

    private func stopObserversOnly() {
        fallbackTimer?.invalidate()
        fallbackTimer = nil
        stopDragTimer()
        settleWorkItem?.cancel()
        settleWorkItem = nil
        axObserver.stop()
        if let dragMonitor {
            NSEvent.removeMonitor(dragMonitor)
            self.dragMonitor = nil
        }
        let wsCenter = NSWorkspace.shared.notificationCenter
        for observer in workspaceObservers {
            wsCenter.removeObserver(observer)
        }
        workspaceObservers = []
        if let appObserver {
            NotificationCenter.default.removeObserver(appObserver)
            self.appObserver = nil
        }
    }

    public func update() {
        guard let clientPID,
              NSRunningApplication(processIdentifier: clientPID)?.isHidden != true,
              let resolved = computePlacement(clientPID: clientPID)
        else {
            if panel.isVisible {
                panel.orderOut(nil)
            }
            return
        }
        if resolved != lastPlacement {
            lastPlacement = resolved
            placement = resolved
            panel.setFrame(resolved.frame, display: true)
            onPlacementChange?(resolved)
        }
        applyOrdering(clientPID: clientPID)
    }

    private func computePlacement(clientPID: pid_t) -> DockPlacement? {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        let raw = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] ?? []
        let windows = raw.compactMap(WindowInfo.init(dictionary:))
        guard DockGeometry.isClientVisible(in: windows, pid: clientPID, ignoringPIDs: [getpid()]),
              let client = DockGeometry.clientWindow(in: windows, pid: clientPID),
              let primary = NSScreen.screens.first
        else { return nil }
        let screens = NSScreen.screens
        let clientRect = DockGeometry.appKitRect(fromCG: client.bounds, primaryScreenHeight: primary.frame.height)
        let screenIndex = DockGeometry.bestScreenIndex(for: clientRect, in: screens.map(\.frame)) ?? 0
        let visibleFrame = screens[screenIndex].visibleFrame
        let expanded = DockGeometry.dockedPlacement(
            client: clientRect,
            expandedWidth: expandedWidth,
            collapsed: false,
            collapsedWidth: collapsedWidth,
            preferredEdge: preferredEdge,
            screen: visibleFrame
        )
        let shouldCollapse = isCollapsed || (autoCollapseOnOverlap && expanded.overlapsClient)
        guard shouldCollapse else { return expanded }
        return DockGeometry.dockedPlacement(
            client: clientRect,
            expandedWidth: expandedWidth,
            collapsed: true,
            collapsedWidth: collapsedWidth,
            preferredEdge: preferredEdge,
            screen: visibleFrame
        )
    }

    private func applyOrdering(clientPID: pid_t) {
        let frontPID = NSWorkspace.shared.frontmostApplication?.processIdentifier
        let wasVisible = panel.isVisible
        if frontPID == clientPID {
            panel.level = .floating
            if !wasVisible {
                panel.orderFrontRegardless()
                logger.info("Panel shown at \(self.panel.frame.debugDescription, privacy: .public)")
            }
            return
        }
        panel.level = .normal
        if let appWindow = NSApp.windows.first(where: { $0 !== panel && $0.isVisible && $0.canBecomeMain }) {
            panel.order(.below, relativeTo: appWindow.windowNumber)
        } else if !wasVisible {
            panel.orderFrontRegardless()
        }
    }
}

private extension ClientDockController {
    func installObservers() {
        let wsCenter = NSWorkspace.shared.notificationCenter
        let names: [Notification.Name] = [
            NSWorkspace.didActivateApplicationNotification,
            NSWorkspace.didDeactivateApplicationNotification,
            NSWorkspace.didHideApplicationNotification,
            NSWorkspace.didUnhideApplicationNotification,
            NSWorkspace.activeSpaceDidChangeNotification
        ]
        workspaceObservers = names.map { name in
            wsCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.update() }
            }
        }
        appObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.update() }
        }
        dragMonitor = NSEvent.addGlobalMonitorForEvents(matching: [
            .leftMouseDragged,
            .leftMouseUp
        ]) { [weak self] event in
            let type = event.type
            MainActor.assumeIsolated { self?.handleDragEvent(type) }
        }
    }

    func handleDragEvent(_ type: NSEvent.EventType) {
        guard let clientPID else { return }
        switch type {
        case .leftMouseDragged:
            guard NSWorkspace.shared.frontmostApplication?.processIdentifier == clientPID else { return }
            settleWorkItem?.cancel()
            settleWorkItem = nil
            startDragTimer()
        case .leftMouseUp:
            guard dragTimer != nil else { return }
            stopDragTimer()
            let item = DispatchWorkItem { [weak self] in
                MainActor.assumeIsolated { self?.update() }
            }
            settleWorkItem?.cancel()
            settleWorkItem = item
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: item)
        default:
            break
        }
    }

    func startDragTimer() {
        guard dragTimer == nil else { return }
        let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.update() }
        }
        RunLoop.main.add(timer, forMode: .common)
        dragTimer = timer
    }

    func stopDragTimer() {
        dragTimer?.invalidate()
        dragTimer = nil
    }
}

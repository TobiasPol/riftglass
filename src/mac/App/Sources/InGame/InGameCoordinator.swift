import AppKit
import LeagueKit
import Observation
import os
import OverlayKit
import StatsKit
import SwiftUI

/// Everything that runs while the game process is alive: Live Client polling (1 Hz), the Tab
/// hotkey, the click-through overlays and the rank lookup. Nothing of this runs outside a game.
@MainActor
@Observable
final class InGameCoordinator {
    private(set) var snapshot: LiveGameSnapshot?
    var ranks: [String: PlayerRank] = [:]
    var isTabHeld = false
    var lastGame: GameSummary?
    /// Detected mode of the running game (lobby queue if plausible, else Live Client).
    private(set) var queue: GameQueue?

    @ObservationIgnored let champSelect: ChampSelectCoordinator
    @ObservationIgnored let settings: AppSettings
    @ObservationIgnored let preview = OverlayPreviewController()
    @ObservationIgnored let rankLookup = RankLookup()
    @ObservationIgnored var rankRegion: String?
    @ObservationIgnored var preloadedRanks: [PreloadedPlayerRank] = []
    @ObservationIgnored private var liveClient: LiveClient?
    @ObservationIgnored private var pollTask: Task<Void, Never>?
    @ObservationIgnored var hotkey: HotkeyMonitor?
    @ObservationIgnored var tabPanel: OverlayPanel?
    @ObservationIgnored var lastTabLayoutKey: String?
    @ObservationIgnored var bannerPanel: OverlayPanel?
    @ObservationIgnored var bannerDismissTask: Task<Void, Never>?
    @ObservationIgnored var bannerRemaining: TimeInterval = 20
    @ObservationIgnored var bannerVisibleSince: Date?
    @ObservationIgnored var bannerDone = false
    @ObservationIgnored var firstSnapshotAt: Date?
    @ObservationIgnored var cachedGameBounds: (rect: CGRect, updatedAt: Date)?
    @ObservationIgnored private var rememberedQueue: GameQueue?
    /// What the skill-point overlay currently shows (nil = hidden).
    @ObservationIgnored var skillAdvice: SkillAdvice?
    @ObservationIgnored var skillPanel: OverlayPanel?
    /// Skill order for the current champion; nil until resolved (champ select or OP.GG).
    @ObservationIgnored var skillOrder: [String]?
    @ObservationIgnored var skillOrderTask: Task<Void, Never>?
    /// ARAM: Mayhem augment list for the player's champion (`InGameCoordinator+Augments`).
    var augmentBoard: AugmentBoard?
    @ObservationIgnored var augmentTracker = AugmentPickTracker()
    /// The tracker's current prompt, kept while the panel is hidden (app switch, Tab held).
    @ObservationIgnored var augmentPrompt: AugmentPickPrompt?
    /// What the augment panel currently shows (nil = hidden).
    @ObservationIgnored var shownAugmentContent: AugmentPanelContent?
    /// ⌥A state for the augment overlay, reset every game.
    @ObservationIgnored var augmentOverride = AugmentOverride.auto
    @ObservationIgnored var augmentPanel: OverlayPanel?
    /// Runs only while the augment list waits for a card click.
    @ObservationIgnored let cardClicks = ClickMonitor()
    @ObservationIgnored var augmentTask: Task<Void, Never>?
    @ObservationIgnored var recognizedOffer: RecognizedAugmentOffer?
    @ObservationIgnored var cardScanTask: Task<Void, Never>?
    @ObservationIgnored var augmentLoadFailures = 0
    @ObservationIgnored var shopPanel: OverlayPanel?
    @ObservationIgnored var shownShopItemID: Int?
    @ObservationIgnored var shopWasDead = false
    @ObservationIgnored var shopRespawnedAt: Double?
    @ObservationIgnored var activationObserver: (any NSObjectProtocol)?
    @ObservationIgnored var screenObserver: (any NSObjectProtocol)?
    @ObservationIgnored private let logger = Logger(subsystem: "de.polleydigital.riftglass", category: "InGame")

    init(champSelect: ChampSelectCoordinator, settings: AppSettings) {
        self.champSelect = champSelect
        self.settings = settings
        lastGame = settings.recentGames.first
    }

    var isRunning: Bool {
        pollTask != nil
    }

    func start(evaluator: LocalTrustEvaluator, rememberedQueue: GameQueue?) {
        guard pollTask == nil else { return }
        logger.info("Game detected – starting Live Client polling")
        preview.dismiss()
        snapshot = nil
        queue = nil
        self.rememberedQueue = rememberedQueue
        resetSkills()
        resetAugments()
        resetShopReady()
        ranks = [:]
        rankRegion = nil
        rankLookup.reset()
        resetBanner()
        cachedGameBounds = nil
        let client = LiveClient(evaluator: evaluator)
        liveClient = client
        pollTask = Task { [weak self] in
            for await snapshot in await client.snapshots() {
                self?.handle(snapshot)
            }
        }
        startHotkey()
        observeActivation()
    }

    func stop() {
        guard pollTask != nil else { return }
        if let snapshot, let summary = GameSummary(snapshot: snapshot, plan: snapshot.me.flatMap(itemPlan(for:))) {
            lastGame = summary
            settings.recordGame(summary)
        }
        snapshot = nil
        pollTask?.cancel()
        pollTask = nil
        let client = liveClient
        liveClient = nil
        Task { await client?.stop() }
        hotkey?.stop()
        hotkey = nil
        rankLookup.reset()
        rankRegion = nil
        preloadedRanks = []
        resetBanner()
        cachedGameBounds = nil
        tabPanel?.dismiss()
        lastTabLayoutKey = nil
        resetSkills()
        resetAugments()
        resetShopReady()
        isTabHeld = false
        logger.info("Game ended")
    }

    // MARK: - Snapshots

    private func handle(_ snapshot: LiveGameSnapshot) {
        guard isRunning else { return }
        if self.snapshot == nil {
            firstSnapshotAt = Date()
            let region = settings.effectiveRegion ?? "nil"
            logger.notice("""
            First snapshot: \(snapshot.players.count) players, me=\(snapshot.me != nil), \
            region=\(region, privacy: .public), mode=\(snapshot.stats.gameMode ?? "nil", privacy: .public), \
            map=\(snapshot.stats.mapNumber ?? -1)
            """)
            queue = GameQueue.resolvedInGame(
                remembered: rememberedQueue,
                liveGameMode: snapshot.stats.gameMode,
                mapNumber: snapshot.stats.mapNumber
            )
            let resolved = String(describing: queue)
            logger.notice("Queue resolved: \(resolved, privacy: .public)")
        }
        self.snapshot = snapshot
        logTick(snapshot)
        // Strict overlay priority: augments first (prevents a 70 ms skill-pill flash at t=0).
        updateAugmentOverlay(snapshot)
        updateSkillOverlay(snapshot)
        updateShopReadyOverlay(snapshot)
        queryRanksIfNeeded(for: snapshot)
        showBannerIfReady(snapshot)
        refreshTabLayoutIfChanged(snapshot)
    }

    /// Debug trace, one line per snapshot (`info` is not persisted; `log stream --level info`).
    private func logTick(_ snapshot: LiveGameSnapshot) {
        let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier == LeagueBundleID.game
        let tab = isTabHeld, aug = augmentPanel?.isVisible ?? false, skill = skillPanel?.isVisible ?? false
        logger.info("""
        tick t=\(Int(snapshot.stats.gameTime)) mode=\(snapshot.stats.gameMode ?? "nil", privacy: .public) \
        lvl=\(snapshot.activePlayer?.level ?? -1) dead=\(snapshot.me?.isDead ?? false) front=\(front) \
        tab=\(tab) augPanel=\(aug) skillPanel=\(skill)
        """)
    }

    // MARK: - Overlays

    /// Tab (held overlay) and ⌥A (augment toggle) share one listen-only tap.
    private func startHotkey() {
        guard HotkeyMonitor.hasPermission else {
            logger.notice("Hotkeys off – Input Monitoring not granted")
            return
        }
        let monitor = HotkeyMonitor()
        monitor.toggleKeyCode = settings.resolvedAugmentToggleKeyCode
        monitor.isActive = { NSWorkspace.shared.frontmostApplication?.bundleIdentifier == LeagueBundleID.game }
        monitor.onTabChange = { [weak self] down in
            guard let self, settings.tabOverlayEnabled || !down else { return }
            setTabHeld(down)
        }
        monitor.onToggle = { [weak self] in self?.toggleAugmentOverlay() }
        if monitor.start() {
            hotkey = monitor
        }
        logger.notice("Hotkeys started: \(monitor.isRunning)")
    }

    func dismissGameOverlaysOnDeactivate() {
        hideSkills()
        hideShopReady()
        refreshAugmentOverlay()
        setTabHeld(false)
        pauseBanner()
    }
}

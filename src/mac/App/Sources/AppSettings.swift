import Foundation
import LeagueKit
import Observation
import OverlayKit
import StatsKit

/// User preferences, persisted in `UserDefaults`.
@MainActor
@Observable
final class AppSettings {
    static let shared = AppSettings()

    private enum Key {
        static let tabOverlay = "tabOverlayEnabled"
        static let ranks = "opggRanksEnabled"
        static let goldEstimate = "goldEstimateEnabled"
        static let region = "lastRegion"
        static let manualRegion = "manualRegion"
        static let onboarding = "onboardingCompleted"
        static let plannedBuild = "plannedBuild"
        static let skillOverlay = "skillOverlayEnabled"
        static let skillOffset = "skillOverlayOffset"
        static let autoItemSet = "autoImportItemSet"
        static let autoRunes = "autoImportRunes"
        static let lastQueue = "lastQueue"
        static let briefing = "champSelectBriefingEnabled"
        static let draftOptions = "champSelectDraftOptionsEnabled"
        static let augmentOverlay = "augmentOverlayEnabled"
        static let toggleKey = "augmentToggleKeyCode"
        static let objectiveTimers = "objectiveTimersEnabled"
        static let recentGames = "recentGames"
        static let augmentPicks = "augmentPicks"
        static let panelDockEdge = "panelDockEdge"
        static let panelCollapsed = "panelCollapsed"
        static let companionAlwaysDocked = "companionAlwaysDocked"
        static let augmentCardScan = "augmentCardScanEnabled"
        static let shopReadyHint = "shopReadyHintEnabled"
    }

    @ObservationIgnored private let defaults: UserDefaults

    var tabOverlayEnabled: Bool {
        didSet { defaults.set(tabOverlayEnabled, forKey: Key.tabOverlay) }
    }

    var ranksEnabled: Bool {
        didSet { defaults.set(ranksEnabled, forKey: Key.ranks) }
    }

    /// Item-value difference per lane. Policy risk → off by default (COMPLIANCE.md).
    var goldEstimateEnabled: Bool {
        didSet { defaults.set(goldEstimateEnabled, forKey: Key.goldEstimate) }
    }

    /// Platform region from the LCU, remembered because the client is closed in game.
    var region: String? {
        didSet { defaults.set(region, forKey: Key.region) }
    }

    /// Optional manual region override (nil = Automatic from client).
    var manualRegion: String? {
        didSet { defaults.set(manualRegion, forKey: Key.manualRegion) }
    }

    var plannedBuild: BuildOption? {
        didSet { defaults.set(try? JSONEncoder().encode(plannedBuild), forKey: Key.plannedBuild) }
    }

    var skillOverlayEnabled: Bool {
        didSet { defaults.set(skillOverlayEnabled, forKey: Key.skillOverlay) }
    }

    var skillOverlayOffset: Double {
        didSet {
            let clamped = min(0.40, max(0.10, skillOverlayOffset))
            if clamped != skillOverlayOffset {
                skillOverlayOffset = clamped
                return
            }
            defaults.set(skillOverlayOffset, forKey: Key.skillOffset)
        }
    }

    var augmentOverlayEnabled: Bool {
        didSet { defaults.set(augmentOverlayEnabled, forKey: Key.augmentOverlay) }
    }

    var augmentToggleKeyCode: Int64 {
        didSet { defaults.set(Int(augmentToggleKeyCode), forKey: Key.toggleKey) }
    }

    var objectiveTimersEnabled: Bool {
        didSet { defaults.set(objectiveTimersEnabled, forKey: Key.objectiveTimers) }
    }

    var autoImportItemSet: Bool {
        didSet { defaults.set(autoImportItemSet, forKey: Key.autoItemSet) }
    }

    /// After lock-in: also import the first option's runes and spells (opt-in, COMPLIANCE.md).
    var autoImportRunes: Bool {
        didSet { defaults.set(autoImportRunes, forKey: Key.autoRunes) }
    }

    var briefingEnabled: Bool {
        didSet { defaults.set(briefingEnabled, forKey: Key.briefing) }
    }

    var draftOptionsEnabled: Bool {
        didSet { defaults.set(draftOptionsEnabled, forKey: Key.draftOptions) }
    }

    var lastQueue: GameQueue? {
        didSet { defaults.set(try? JSONEncoder().encode(lastQueue), forKey: Key.lastQueue) }
    }

    var recentGames: [GameSummary] {
        didSet { defaults.set(try? JSONEncoder().encode(recentGames), forKey: Key.recentGames) }
    }

    /// Augments of the player's recent ARAM: Mayhem games, from the client's match history.
    var augmentPicks: [AugmentPickRecord] {
        didSet { defaults.set(try? JSONEncoder().encode(augmentPicks), forKey: Key.augmentPicks) }
    }

    var onboardingCompleted: Bool {
        didSet { defaults.set(onboardingCompleted, forKey: Key.onboarding) }
    }

    var panelDockEdge: DockEdge {
        didSet { defaults.set(panelDockEdge.rawValue, forKey: Key.panelDockEdge) }
    }

    var panelCollapsed: Bool {
        didSet { defaults.set(panelCollapsed, forKey: Key.panelCollapsed) }
    }

    var companionAlwaysDocked: Bool {
        didSet { defaults.set(companionAlwaysDocked, forKey: Key.companionAlwaysDocked) }
    }

    /// Single-shot ScreenCaptureKit + Vision OCR highlighting on offered ARAM: Mayhem augment cards.
    var augmentCardScanEnabled: Bool {
        didSet { defaults.set(augmentCardScanEnabled, forKey: Key.augmentCardScan) }
    }

    /// Compact "Ready: <item>" pill in the fountain when enough gold for the next planned item.
    var shopReadyHintEnabled: Bool {
        didSet { defaults.set(shopReadyHintEnabled, forKey: Key.shopReadyHint) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: [
            Key.tabOverlay: true, Key.ranks: true, Key.goldEstimate: false,
            Key.skillOverlay: true, Key.skillOffset: 0.20, Key.autoItemSet: true,
            Key.autoRunes: false, Key.briefing: true, Key.draftOptions: true,
            Key.augmentOverlay: true, Key.toggleKey: Int(HotkeyMonitor.toggleKeyCode),
            Key.objectiveTimers: true, Key.panelDockEdge: DockEdge.auto.rawValue,
            Key.panelCollapsed: false, Key.companionAlwaysDocked: true,
            Key.augmentCardScan: true, Key.shopReadyHint: true
        ])
        tabOverlayEnabled = defaults.bool(forKey: Key.tabOverlay)
        ranksEnabled = defaults.bool(forKey: Key.ranks)
        goldEstimateEnabled = defaults.bool(forKey: Key.goldEstimate)
        region = defaults.string(forKey: Key.region)
        manualRegion = defaults.string(forKey: Key.manualRegion).flatMap { $0.isEmpty ? nil : $0 }
        onboardingCompleted = defaults.bool(forKey: Key.onboarding)
        skillOverlayEnabled = defaults.bool(forKey: Key.skillOverlay)
        skillOverlayOffset = min(0.40, max(0.10, defaults.double(forKey: Key.skillOffset)))
        autoImportItemSet = defaults.bool(forKey: Key.autoItemSet)
        autoImportRunes = defaults.bool(forKey: Key.autoRunes)
        briefingEnabled = defaults.bool(forKey: Key.briefing)
        draftOptionsEnabled = defaults.bool(forKey: Key.draftOptions)
        augmentOverlayEnabled = defaults.bool(forKey: Key.augmentOverlay)
        augmentToggleKeyCode = Int64(defaults.integer(forKey: Key.toggleKey))
        objectiveTimersEnabled = defaults.bool(forKey: Key.objectiveTimers)
        panelDockEdge = defaults.string(forKey: Key.panelDockEdge).flatMap(DockEdge.init(rawValue:)) ?? .auto
        panelCollapsed = defaults.bool(forKey: Key.panelCollapsed)
        companionAlwaysDocked = defaults.bool(forKey: Key.companionAlwaysDocked)
        augmentCardScanEnabled = defaults.bool(forKey: Key.augmentCardScan)
        shopReadyHintEnabled = defaults.bool(forKey: Key.shopReadyHint)
        lastQueue = defaults.data(forKey: Key.lastQueue).flatMap { try? JSONDecoder().decode(GameQueue.self, from: $0) }
        plannedBuild = defaults.data(forKey: Key.plannedBuild)
            .flatMap { try? JSONDecoder().decode(BuildOption.self, from: $0) }
        recentGames = defaults.data(forKey: Key.recentGames)
            .flatMap { try? JSONDecoder().decode([GameSummary].self, from: $0) } ?? []
        augmentPicks = defaults.data(forKey: Key.augmentPicks)
            .flatMap { try? JSONDecoder().decode([AugmentPickRecord].self, from: $0) } ?? []
    }
}

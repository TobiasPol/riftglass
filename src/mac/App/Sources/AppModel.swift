import Foundation
import LeagueKit
import Observation
import os
import OverlayKit
import StatsKit

/// Root of the app: watches League processes, owns the LCU connection and switches subsystems
/// on and off according to `GameflowStateMachine` (PLAN §4.1).
@MainActor
@Observable
final class AppModel {
    private(set) var mode: AppMode = .dormant
    private(set) var isLCUConnected = false
    private(set) var setupError: String?
    var dockPlacement: DockPlacement?
    var isPanelEffectivelyCollapsed = false
    let champSelect: ChampSelectCoordinator
    let inGame: InGameCoordinator
    let settings: AppSettings

    @ObservationIgnored var machine = GameflowStateMachine()
    @ObservationIgnored private let watcher = ClientWatcher()
    @ObservationIgnored private var connection: LCUConnection?
    @ObservationIgnored private var watchTask: Task<Void, Never>?
    @ObservationIgnored private var regionTask: Task<Void, Never>?
    @ObservationIgnored private var augmentPicksTask: Task<Void, Never>?
    @ObservationIgnored private var postGameTask: Task<Void, Never>?
    @ObservationIgnored private var postGameTaskID = UUID()
    @ObservationIgnored private var postGameEnriched = false
    @ObservationIgnored var preloadRanksTask: Task<Void, Never>?
    @ObservationIgnored private var evaluator: LocalTrustEvaluator?
    @ObservationIgnored var panel: ChampSelectPanel?
    @ObservationIgnored var dock: ClientDockController?
    @ObservationIgnored var expandedOverrideForMode: AppMode?
    @ObservationIgnored private let logger = Logger(subsystem: "de.polleydigital.riftglass", category: "AppModel")

    init(settings: AppSettings = .shared) {
        let champSelect = ChampSelectCoordinator(settings: settings)
        self.champSelect = champSelect
        self.settings = settings
        inGame = InGameCoordinator(champSelect: champSelect, settings: settings)
        do {
            evaluator = try LocalTrustEvaluator.bundled()
        } catch {
            setupError = String(localized: "Riot certificate missing from the app bundle.")
            logger.fault("riotgames.pem missing: \(error.localizedDescription, privacy: .public)")
        }
    }

    func start() {
        guard watchTask == nil else { return }
        Task.detached(priority: .background) { CacheManager.prune() }
        let stream = watcher.processes()
        watchTask = Task { [weak self] in
            for await processes in stream {
                self?.handle(processes)
            }
        }
    }

    private func handle(_ processes: LeagueProcesses) {
        apply(.processesChanged(processes))
        guard let pid = processes.clientUxPID else { return disconnect() }
        if connection?.pid != pid {
            connect(to: pid)
        } else if shouldDock(in: mode) {
            updateDockState()
        }
    }

    private func connect(to pid: pid_t) {
        disconnect()
        guard let evaluator else { return }
        let connection = LCUConnection(pid: pid, evaluator: evaluator) { [weak self] event in
            self?.handle(event)
        }
        self.connection = connection
        connection.start()
    }

    private func disconnect() {
        regionTask?.cancel()
        regionTask = nil
        augmentPicksTask?.cancel()
        augmentPicksTask = nil
        postGameTask?.cancel()
        postGameTask = nil
        preloadRanksTask?.cancel()
        preloadRanksTask = nil
        postGameEnriched = false
        guard let connection else { return }
        connection.stop()
        self.connection = nil
        isLCUConnected = false
        champSelect.setClient(nil)
        apply(.lcuDisconnected)
    }

    private func handle(_ event: LCUConnectionEvent) {
        switch event {
        case let .connected(client):
            isLCUConnected = true
            champSelect.setClient(client)
            champSelect.prepare()
            rememberRegion(client)
        case let .phase(phase):
            let changed = apply(.phaseChanged(phase))
            if phase == .gameStart, let client = champSelect.lcu {
                preloadGameRanks(client: client)
            }
            if !changed, mode == .postGame, !postGameEnriched,
               phase == .preEndOfGame || phase == .endOfGame {
                fetchPostGameStats()
            }
        case let .queue(queue):
            if let queue, queue != settings.lastQueue {
                logger.info("Queue \(queue.id ?? 0) → \(queue.mode.rawValue, privacy: .public)")
                settings.lastQueue = queue
            }
            champSelect.setQueue(queue)
        case let .champSelect(session):
            champSelect.update(session: session)
        case .champSelectEnded:
            champSelect.update(session: nil)
        }
    }

    /// The LCU is closed in game, so the region for rank lookups is stored while it runs.
    private func rememberRegion(_ client: LCUClient) {
        regionTask?.cancel()
        regionTask = Task { [weak self] in
            // The client answers only after the login, which can take minutes.
            for attempt in 0... {
                guard !Task.isCancelled, let self, isLCUConnected else { return }
                if let region = try? await client.region() {
                    guard !Task.isCancelled, isLCUConnected else { return }
                    settings.region = region
                    refreshAugmentPicks(client)
                    return
                }
                try? await Task.sleep(for: .seconds(attempt < 3 ? 2 : 10))
            }
        }
    }

    /// The LCU is closed in game, so the augments of past games are stored while it runs.
    private func refreshAugmentPicks(_ client: LCUClient, isRetry: Bool = false) {
        augmentPicksTask?.cancel()
        augmentPicksTask = Task { [weak self, logger] in
            do {
                let recent = try await client.recentAugmentPicks()
                guard !Task.isCancelled, let self else { return }
                let merged = settings.augmentPicks.merging(recent, limit: AppSettings.maxAugmentPickGames)
                guard merged != settings.augmentPicks else { return }
                settings.augmentPicks = merged
                champSelect.augmentPicksChanged()
                logger.info("Augment picks of \(merged.count) Mayhem games known")
            } catch {
                logger.notice("Match history unavailable: \(String(describing: type(of: error)), privacy: .public)")
                guard !isRetry, !Task.isCancelled, let self, mode == .postGame else { return }
                try? await Task.sleep(for: .seconds(6))
                guard !Task.isCancelled, mode == .postGame, isLCUConnected else { return }
                refreshAugmentPicks(client, isRetry: true)
            }
        }
    }

    @discardableResult
    private func apply(_ input: GameflowStateMachine.Input) -> Bool {
        guard let newMode = machine.handle(input) else { return false }
        logger.info("Mode → \(String(describing: newMode), privacy: .public)")
        mode = newMode
        expandedOverrideForMode = nil
        if newMode == .champSelect {
            champSelect.activate()
            if let client = champSelect.lcu {
                refreshAugmentPicks(client)
            }
        } else {
            champSelect.deactivate()
        }
        if newMode == .inGame, let evaluator {
            champSelect.prepare()
            inGame.start(evaluator: evaluator, rememberedQueue: settings.lastQueue)
        } else {
            preloadRanksTask?.cancel()
            preloadRanksTask = nil
            inGame.stop()
        }
        postGameEnriched = false
        if newMode == .postGame {
            fetchPostGameStats()
        } else {
            postGameTask?.cancel()
            postGameTask = nil
        }
        updateDockState()
        return true
    }

    private func fetchPostGameStats() {
        guard !postGameEnriched, postGameTask == nil else { return }
        let taskID = UUID()
        postGameTaskID = taskID
        postGameTask = Task { [weak self] in
            defer {
                if self?.postGameTaskID == taskID {
                    self?.postGameTask = nil
                }
            }
            for attempt in 0 ..< 10 {
                guard !Task.isCancelled, let self, !postGameEnriched, let lcu = champSelect.lcu else { return }
                if let stats = try? await lcu.endOfGameStats(), stats.hasScoreboardData {
                    guard !Task.isCancelled else { return }
                    postGameEnriched = true
                    inGame.applyEndOfGameStats(stats)
                    return
                }
                if attempt < 9 {
                    try? await Task.sleep(for: .seconds(2))
                }
            }
        }
    }
}

import AppKit
import LeagueKit
import os

/// What a live LCU connection reports to the app.
enum LCUConnectionEvent: Sendable {
    case connected(LCUClient)
    case phase(GameflowPhase)
    /// Queue of the current lobby/game (nil outside a lobby).
    case queue(GameQueue?)
    case champSelect(ChampSelectSession)
    case champSelectEnded
}

/// Lifecycle of one LCU instance (one `LeagueClientUx` PID): resolve credentials, open REST + WAMP,
/// re-read state after every (re)subscribe and forward relevant events. Cancelled when the PID goes away.
@MainActor
final class LCUConnection {
    let pid: pid_t
    private let installDirectory: URL?
    private let evaluator: LocalTrustEvaluator
    private let handler: @MainActor (LCUConnectionEvent) -> Void
    private var task: Task<Void, Never>?
    private let logger = Logger(subsystem: "de.polleydigital.riftglass", category: "LCUConnection")

    init(pid: pid_t, evaluator: LocalTrustEvaluator, handler: @escaping @MainActor (LCUConnectionEvent) -> Void) {
        self.pid = pid
        self.evaluator = evaluator
        self.handler = handler
        // `.../Contents/LoL/League of Legends.app` → install directory `.../Contents/LoL`.
        installDirectory = NSRunningApplication(processIdentifier: pid)?.bundleURL?.deletingLastPathComponent()
    }

    func start() {
        task = Task { [weak self] in await self?.run() }
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    private func run() async {
        guard let credentials = await resolveCredentials(), !Task.isCancelled else { return }
        logger.info("LCU found on port \(credentials.port)")
        let client = LCUClient(credentials: credentials, evaluator: evaluator)
        handler(.connected(client))
        let stream = LCUEventStream(credentials: credentials, evaluator: evaluator)
        for await message in await stream.messages() {
            switch message {
            case .subscribed: await refreshState(client)
            case let .event(event): dispatch(event)
            }
        }
        await stream.stop()
    }

    /// Arguments are there immediately after launch; retry briefly in case the process is still starting.
    private func resolveCredentials() async -> LCUCredentials? {
        let resolver = CredentialResolver()
        var delay = 0.25
        while !Task.isCancelled {
            if let credentials = resolver.resolve(clientUxPID: pid, installDirectory: installDirectory) {
                return credentials
            }
            try? await Task.sleep(for: .seconds(delay))
            delay = min(delay * 2, 5)
        }
        return nil
    }

    private func refreshState(_ client: LCUClient) async {
        guard let phase = try? await client.get("/lol-gameflow/v1/gameflow-phase", as: GameflowPhase.self),
              !Task.isCancelled
        else { return }
        await refreshQueue(client)
        guard !Task.isCancelled else { return }
        handler(.phase(phase))
        if phase == .champSelect,
           let session = try? await client.get("/lol-champ-select/v1/session", as: ChampSelectSession.self),
           !Task.isCancelled {
            handler(.champSelect(session))
        }
    }

    /// Initial queue after (re)subscribing; later changes arrive as gameflow-session events. Outside a
    /// lobby the client answers 404 ("No gameflow session exists"), which just means "no queue".
    private func refreshQueue(_ client: LCUClient) async {
        do {
            let queue = try await client.currentQueue()
            if !Task.isCancelled {
                handler(.queue(queue))
            }
        } catch LCUError.http(status: 404, _) {
            if !Task.isCancelled {
                handler(.queue(nil))
            }
        } catch {
            // Keep existing queue on transient errors.
        }
    }

    private func dispatch(_ event: LCUEvent) {
        switch event.uri {
        case "/lol-gameflow/v1/gameflow-phase":
            if let phase = try? event.decode(GameflowPhase.self) {
                handler(.phase(phase))
            }
        case "/lol-gameflow/v1/session":
            if event.eventType == .delete {
                handler(.queue(nil))
            } else if let queue = try? event.decode(GameflowSession.self).queue {
                // The session briefly reports queue -1 while a lobby is created; keep the last real queue.
                handler(.queue(queue))
            }
        case "/lol-champ-select/v1/session":
            if event.eventType == .delete {
                handler(.champSelectEnded)
            } else if let session = try? event.decode(ChampSelectSession.self) {
                handler(.champSelect(session))
            } else {
                logger.error("Could not decode champ-select session event")
            }
        default:
            break
        }
    }
}

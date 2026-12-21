import CryptoKit
import Foundation

/// Small disk cache with a time-to-live, in `~/Library/Caches/Riftglass/<name>/`.
/// Keeps OP.GG traffic low: one request per champion/role per TTL, and a pause after a failure.
public actor ResponseCache {
    private let directory: URL
    private let timeToLive: TimeInterval
    private let now: @Sendable () -> Date
    /// Fetches still running, so concurrent callers (a burst of hover changes) send one request.
    private var inFlight: [String: Task<String, any Error>] = [:]
    /// Failed fetches and until when they are not repeated.
    private var failures: [String: (error: any Error, retryAt: Date)] = [:]

    /// Pause after a failed fetch. Champ select asks on every session update, several times a second.
    public static let failureRetryInterval: TimeInterval = 30
    /// Age up to which an expired answer still beats none – about one patch.
    static let staleLifetime: TimeInterval = 14 * 24 * 3600

    public init(
        name: String,
        timeToLive: TimeInterval = 6 * 3600,
        directory: URL? = nil,
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.directory = directory
            ?? URL.cachesDirectory.appending(path: "Riftglass/\(name)", directoryHint: .isDirectory)
        self.timeToLive = timeToLive
        self.now = now
    }

    /// The parsed answer for `key`: from the cache while it is fresh, else from `fetch`. An answer that
    /// `parse` rejects is never stored. When fetching fails, an expired answer (`staleLifetime`) is used
    /// if there is one; the source is asked again after `failureRetryInterval`.
    public func load<Value: Sendable>(
        _ key: String,
        parse: @escaping @Sendable (String) throws -> Value,
        fetch: @escaping @Sendable () async throws -> String
    ) async throws -> Value {
        if let cached = value(for: key), let parsed = try? parse(cached) {
            return parsed
        }
        do {
            return try await parse(fetchUnlessFailedRecently(key) {
                let text = try await fetch()
                _ = try parse(text)
                return text
            })
        } catch {
            guard let stale = value(for: key, maxAge: Self.staleLifetime), let parsed = try? parse(stale) else {
                throw error
            }
            return parsed
        }
    }

    /// Drops the pause after failed fetches, so the next `load` asks the source again.
    public func forgetFailures() {
        failures = [:]
    }

    private func fetchUnlessFailedRecently(
        _ key: String,
        _ fetch: @escaping @Sendable () async throws -> String
    ) async throws -> String {
        if let failure = failures[key] {
            guard now() >= failure.retryAt else { throw failure.error }
            failures[key] = nil
        }
        do {
            return try await fetchOnce(for: key, fetch)
        } catch {
            if !(error is CancellationError), (error as? URLError)?.code != .cancelled {
                failures[key] = (error, now().addingTimeInterval(Self.failureRetryInterval))
            }
            throw error
        }
    }

    public func value(for key: String) -> String? {
        value(for: key, maxAge: timeToLive)
    }

    private func value(for key: String, maxAge: TimeInterval) -> String? {
        let url = fileURL(for: key)
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
              let modified = attributes[.modificationDate] as? Date,
              now().timeIntervalSince(modified) < maxAge
        else { return nil }
        return try? String(contentsOf: url, encoding: .utf8)
    }

    /// The stored value regardless of its age – a fallback for when the source cannot be reached.
    public func staleValue(for key: String) -> String? {
        try? String(contentsOf: fileURL(for: key), encoding: .utf8)
    }

    public func store(_ value: String, for key: String) {
        let url = fileURL(for: key)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? Data(value.utf8).write(to: url, options: .atomic)
        try? FileManager.default.setAttributes([.modificationDate: now()], ofItemAtPath: url.path)
    }

    /// Runs `fetch` once for concurrent callers of the same key and stores its text. `fetch` throws
    /// for text that must not be cached (it does not parse); then nothing is stored and the next call
    /// fetches again.
    func fetchOnce(for key: String, _ fetch: @escaping @Sendable () async throws -> String) async throws
        -> String {
        if let running = inFlight[key] {
            return try await running.value
        }
        let task = Task { try await fetch() }
        inFlight[key] = task
        defer { inFlight[key] = nil }
        let text = try await task.value
        store(text, for: key)
        return text
    }

    private func fileURL(for key: String) -> URL {
        let hash = SHA256.hash(data: Data(key.utf8)).prefix(16).map { String(format: "%02x", $0) }.joined()
        return directory.appending(path: "\(hash).txt")
    }
}

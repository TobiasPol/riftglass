import Foundation
@testable import StatsKit
import Testing

/// Counts fetches and answers with whatever is set.
private actor Source {
    private(set) var calls = 0
    private var answer: Result<String, any Error>

    init(_ answer: String) {
        self.answer = .success(answer)
    }

    func set(_ answer: Result<String, any Error>) {
        self.answer = answer
    }

    func fetch() throws -> String {
        calls += 1
        return try answer.get()
    }
}

struct ResponseCacheLoadTests {
    private struct NotANumber: Error {}

    private let clock = TestClock()
    private let cache: ResponseCache

    init() {
        cache = ResponseCache(
            name: "t",
            timeToLive: 3600,
            directory: FileManager.default.temporaryDirectory.appending(path: "rg-\(UUID())"),
            now: { [clock] in clock.date }
        )
    }

    private func load(_ source: Source, key: String = "k") async throws -> Int {
        try await cache.load(key) { text in
            guard let number = Int(text) else { throw NotANumber() }
            return number
        } fetch: {
            try await source.fetch()
        }
    }

    @Test func freshAnswerIsNotFetchedAgain() async throws {
        let source = Source("1")
        #expect(try await load(source) == 1)
        #expect(try await load(source) == 1)
        #expect(await source.calls == 1)
    }

    /// Champ select asks on every session update; offline that was one request each time.
    @Test func failureIsNotRepeatedBeforeThePauseIsOver() async throws {
        let source = Source("1")
        await source.set(.failure(OPGGError.http(503)))
        for _ in 0 ..< 5 {
            await #expect(throws: OPGGError.http(503)) { try await load(source) }
        }
        #expect(await source.calls == 1)
        await source.set(.success("2"))
        clock.date += ResponseCache.failureRetryInterval
        #expect(try await load(source) == 2)
        #expect(await source.calls == 2)
    }

    @Test func pauseBelongsToOneKeyAndCanBeSkipped() async throws {
        let source = Source("1")
        await source.set(.failure(URLError(.notConnectedToInternet)))
        await #expect(throws: URLError.self) { try await load(source) }
        await source.set(.success("3"))
        #expect(try await load(source, key: "other") == 3)
        await #expect(throws: URLError.self) { try await load(source) }
        await cache.forgetFailures()
        #expect(try await load(source) == 3)
    }

    @Test func expiredAnswerBridgesAnOutageForOnePatch() async throws {
        let source = Source("1")
        _ = try await load(source)
        clock.date += 3601
        await source.set(.failure(OPGGError.http(503)))
        #expect(try await load(source) == 1)
        #expect(try await load(source) == 1)
        #expect(await source.calls == 2) // the pause holds while the old answer is shown
        await source.set(.success("nonsense"))
        clock.date += ResponseCache.failureRetryInterval
        #expect(try await load(source) == 1) // an unusable answer does not replace it
        clock.date += ResponseCache.staleLifetime
        await #expect(throws: NotANumber.self) { try await load(source) }
    }

    @Test func cancelledFetchIsRepeatedAtOnce() async throws {
        let source = Source("1")
        await source.set(.failure(CancellationError()))
        await #expect(throws: CancellationError.self) { try await load(source) }
        await source.set(.success("4"))
        #expect(try await load(source) == 4)
    }
}

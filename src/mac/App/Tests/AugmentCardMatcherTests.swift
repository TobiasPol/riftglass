import CoreGraphics
@testable import Riftglass
import StatsKit
import Testing

struct AugmentCardMatcherTests {
    private func makeEntry(
        id: Int,
        name: String,
        english: String? = nil,
        tier: Int,
        popularity: Double = 1.0,
        fit: BuildFocus.Fit = .none,
        timesPicked: Int = 0
    ) -> AugmentBoard.Entry {
        var entry = AugmentBoard.Entry(
            stat: AugmentStat(id: id, name: english ?? name, tier: tier, popularity: popularity, rarity: .gold),
            name: name,
            iconURL: nil
        )
        entry.fit = fit
        entry.timesPicked = timesPicked
        return entry
    }

    private func makeBoard(_ entries: [AugmentBoard.Entry]) -> AugmentBoard {
        AugmentBoard(championId: 23, columns: [.init(rarity: .gold, entries: entries)])
    }

    @Test func matchesExactFuzzyAndWrappedTitlesAndPicksBest() throws {
        let board = makeBoard([
            makeEntry(id: 1, name: "Klingenwirbel", english: "Spin To Win", tier: 0, popularity: 2.0),
            makeEntry(id: 2, name: "Verwundbarkeit", english: "Vulnerability", tier: 1, popularity: 1.8),
            makeEntry(id: 3, name: "Schneller Rückruf", english: "Speedy Recall", tier: 3, popularity: 0.4)
        ])
        let observations = [
            TextObservation(text: "Spin To Win", midX: 0.16, midY: 0.72), // exact English
            TextObservation(text: "Verwundbarkelt", midX: 0.50, midY: 0.72), // OCR typo (l vs i)
            TextObservation(text: "Schneller", midX: 0.83, midY: 0.76), // wrapped line 1
            TextObservation(text: "Rückruf", midX: 0.83, midY: 0.69) // wrapped line 2
        ]
        let offer = try #require(AugmentCardMatcher.match(observations: observations, board: board))
        #expect(offer.slots.compactMap(\.?.entry.id) == [1, 2, 3])
        #expect(offer.bestSlotIndex == 0)
        #expect(offer.slots[0]?.isBest == true)
        #expect(!offer.suggestReroll)
    }

    @Test func breaksTierTiesByBuildFitAndPastPicks() throws {
        let board = makeBoard([
            makeEntry(id: 10, name: "Alpha Strike", tier: 1, popularity: 2.5, fit: .none, timesPicked: 0),
            makeEntry(id: 11, name: "Beta Guard", tier: 1, popularity: 0.5, fit: .build, timesPicked: 1),
            makeEntry(id: 12, name: "Gamma Burst", tier: 1, popularity: 0.4, fit: .build, timesPicked: 3)
        ])
        let obs = [
            TextObservation(text: "Alpha Strike", midX: 0.15, midY: 0.7),
            TextObservation(text: "Beta Guard", midX: 0.50, midY: 0.7),
            TextObservation(text: "Gamma Burst", midX: 0.85, midY: 0.7)
        ]
        let offer = try #require(AugmentCardMatcher.match(observations: obs, board: board))
        #expect(offer.bestSlotIndex == 2)
    }

    @Test func suggestsRerollWhenAllOffersAreWeak() throws {
        let board = makeBoard([
            makeEntry(id: 20, name: "Weak One", tier: 3),
            makeEntry(id: 21, name: "Weak Two", tier: 4),
            makeEntry(id: 22, name: "Weak Three", tier: 5)
        ])
        let obs = [
            TextObservation(text: "Weak One", midX: 0.15, midY: 0.7),
            TextObservation(text: "Weak Two", midX: 0.50, midY: 0.7),
            TextObservation(text: "Weak Three", midX: 0.85, midY: 0.7)
        ]
        let offer = try #require(AugmentCardMatcher.match(observations: obs, board: board))
        #expect(offer.suggestReroll)
    }

    @Test func returnsNilWhenFewerThanTwoCardsMatch() {
        let board = makeBoard([
            makeEntry(id: 30, name: "Only Match", tier: 0),
            makeEntry(id: 31, name: "Other Augment", tier: 1)
        ])
        let obs = [
            TextObservation(text: "Only Match", midX: 0.15, midY: 0.7),
            TextObservation(text: "Something Unrelated", midX: 0.50, midY: 0.7)
        ]
        #expect(AugmentCardMatcher.match(observations: obs, board: board) == nil)
    }

    @Test func partialTwoCardOfferSuppressesBestPickAndRerollHint() throws {
        let board = makeBoard([
            makeEntry(id: 40, name: "Weak Alpha", tier: 4),
            makeEntry(id: 41, name: "Weak Beta", tier: 5)
        ])
        let obs = [
            TextObservation(text: "Weak Alpha", midX: 0.15, midY: 0.7),
            TextObservation(text: "Unreadable Third", midX: 0.50, midY: 0.7),
            TextObservation(text: "Weak Beta", midX: 0.85, midY: 0.7)
        ]
        let offer = try #require(AugmentCardMatcher.match(observations: obs, board: board))
        #expect(offer.slots.compactMap(\.self).count == 2)
        #expect(offer.bestSlotIndex == nil)
        #expect(!offer.suggestReroll)
    }

    @Test func duplicateMatchFallsBackToNextBestEntry() throws {
        let board = makeBoard([
            makeEntry(id: 50, name: "Frost Bolt", tier: 1),
            makeEntry(id: 51, name: "Frost Boltz", tier: 2),
            makeEntry(id: 52, name: "Solar Flare", tier: 0)
        ])
        let obs = [
            TextObservation(text: "Frost Bolt", midX: 0.15, midY: 0.7),
            TextObservation(text: "Frost Bolt", midX: 0.50, midY: 0.7),
            TextObservation(text: "Solar Flare", midX: 0.85, midY: 0.7)
        ]
        let offer = try #require(AugmentCardMatcher.match(observations: obs, board: board))
        #expect(Set(offer.slots.compactMap(\.?.entry.id)) == [50, 51, 52])
        #expect(offer.bestSlotIndex == 2)
    }
}

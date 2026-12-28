import CoreGraphics
import Foundation
import StatsKit

/// One recognized text line in normalized coordinates (0…1, Vision bottom-left origin).
struct TextObservation: Sendable, Equatable {
    let text: String
    let midX: CGFloat
    let midY: CGFloat
}

/// One matched augment slot on the 3-card ARAM: Mayhem selection screen.
struct RecognizedAugmentSlot: Equatable, Sendable, Identifiable {
    let slotIndex: Int
    let entry: AugmentBoard.Entry
    let isBest: Bool

    var id: Int {
        slotIndex
    }
}

/// Result of matching OCR observations against a champion's OP.GG augment board.
struct RecognizedAugmentOffer: Equatable, Sendable {
    /// Always 3 elements (left, centre, right card).
    let slots: [RecognizedAugmentSlot?]
    let bestSlotIndex: Int?
    let suggestReroll: Bool
}

/// Pure fuzzy matcher mapping OCR text inside the card band to OP.GG augment entries.
enum AugmentCardMatcher {
    private struct Candidate {
        let slotIndex: Int
        let entry: AugmentBoard.Entry
        let score: Int
    }

    static func match(observations: [TextObservation], board: AugmentBoard) -> RecognizedAugmentOffer? {
        let allEntries = board.columns.flatMap(\.entries)
        guard !allEntries.isEmpty else { return nil }
        let slotPhrases = bucketPhrases(from: observations)
        let chosen = resolveSlots(slotPhrases: slotPhrases, entries: allEntries)
        let present = chosen.compactMap(\.self)
        guard present.count >= 2 else { return nil }
        // Only crown a best pick or suggest a reroll when all 3 cards were read; otherwise an unseen
        // card could be Tier 0.
        let isComplete = present.count == 3
        let bestSlot = isComplete ? present.sorted { isBetter($0.entry, than: $1.entry) }.first?.slotIndex : nil
        let finalized = chosen.map { slot in
            slot.map {
                RecognizedAugmentSlot(slotIndex: $0.slotIndex, entry: $0.entry, isBest: $0.slotIndex == bestSlot)
            }
        }
        let suggestReroll = isComplete && present.allSatisfy { $0.entry.stat.tier >= 3 && $0.entry.fit != .item }
        return RecognizedAugmentOffer(slots: finalized, bestSlotIndex: bestSlot, suggestReroll: suggestReroll)
    }

    private static func bucketPhrases(from observations: [TextObservation]) -> [[String]] {
        var buckets: [[TextObservation]] = [[], [], []]
        for obs in observations where obs.midY >= 0.25 {
            let index = obs.midX < 1.0 / 3.0 ? 0 : (obs.midX < 2.0 / 3.0 ? 1 : 2)
            buckets[index].append(obs)
        }
        return buckets.map { bucket in
            candidatePhrases(from: bucket.sorted { $0.midY > $1.midY }.map(\.text))
        }
    }

    /// Greedy assignment: lock the highest-scoring slot first and re-evaluate remaining slots with
    /// the assigned augment IDs excluded so duplicates fall back to their next-best match.
    private static func resolveSlots(
        slotPhrases: [[String]],
        entries: [AugmentBoard.Entry]
    ) -> [RecognizedAugmentSlot?] {
        var chosen: [RecognizedAugmentSlot?] = [nil, nil, nil]
        var usedIDs = Set<Int>()
        var open = Set(0 ..< 3)
        while !open.isEmpty {
            var winner: Candidate?
            for slotIndex in open.sorted() {
                guard let best = bestEntry(for: slotPhrases[slotIndex], entries: entries, excluding: usedIDs) else {
                    continue
                }
                if best.score > (winner?.score ?? 0) {
                    winner = Candidate(slotIndex: slotIndex, entry: best.entry, score: best.score)
                }
            }
            guard let winner else { break }
            open.remove(winner.slotIndex)
            usedIDs.insert(winner.entry.id)
            chosen[winner.slotIndex] = RecognizedAugmentSlot(
                slotIndex: winner.slotIndex, entry: winner.entry, isBest: false
            )
        }
        return chosen
    }

    /// Single lines plus adjacent 2-line joins to handle wrapped card titles.
    private static func candidatePhrases(from lines: [String]) -> [String] {
        var phrases = lines.map(normalize).filter { $0.count >= 3 }
        for idx in 0 ..< max(0, lines.count - 1) {
            let joined = normalize("\(lines[idx]) \(lines[idx + 1])")
            if joined.count >= 4 {
                phrases.append(joined)
            }
        }
        return phrases
    }

    private static func bestEntry(
        for phrases: [String],
        entries: [AugmentBoard.Entry],
        excluding: Set<Int>
    ) -> (entry: AugmentBoard.Entry, score: Int)? {
        var best: (entry: AugmentBoard.Entry, score: Int)?
        for entry in entries where !excluding.contains(entry.id) {
            let targets = [normalize(entry.name), normalize(entry.stat.name)].filter { $0.count >= 3 }
            for phrase in phrases {
                for target in targets {
                    let score = matchScore(phrase: phrase, target: target)
                    guard score > 0, score > (best?.score ?? 0) else { continue }
                    best = (entry, score)
                }
            }
        }
        return best
    }

    private static func matchScore(phrase: String, target: String) -> Int {
        if phrase == target {
            return 1000 + target.count
        }
        if target.count >= 5, phrase.contains(target) || (phrase.count >= 5 && target.contains(phrase)) {
            let overlap = min(phrase.count, target.count)
            let ratio = Double(overlap) / Double(max(phrase.count, target.count))
            return ratio >= 0.72 ? 700 + overlap : 0
        }
        let maxDistance = max(1, target.count / 4)
        let lengthDiff = abs(phrase.count - target.count)
        guard lengthDiff <= maxDistance else { return 0 }
        let dist = levenshtein(phrase, target)
        return dist <= maxDistance ? 500 - dist * 50 + target.count : 0
    }

    /// Best tier first, then build fit, then past picks, then popularity.
    static func isBetter(_ lhs: AugmentBoard.Entry, than rhs: AugmentBoard.Entry) -> Bool {
        if lhs.stat.tier != rhs.stat.tier {
            return lhs.stat.tier < rhs.stat.tier
        }
        if (lhs.fit, lhs.timesPicked) != (rhs.fit, rhs.timesPicked) {
            return (lhs.fit, lhs.timesPicked) > (rhs.fit, rhs.timesPicked)
        }
        return AugmentStat.tierListOrder(lhs.stat, rhs.stat)
    }

    static func normalize(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .lowercased()
            .filter { $0.isLetter || $0.isNumber }
    }

    static func levenshtein(_ lhs: String, _ rhs: String) -> Int {
        let lhsChars = Array(lhs), rhsChars = Array(rhs)
        if lhsChars.isEmpty { return rhsChars.count }
        if rhsChars.isEmpty { return lhsChars.count }
        var row = Array(0 ... rhsChars.count)
        for rowIndex in 1 ... lhsChars.count {
            var prev = row[0]
            row[0] = rowIndex
            for colIndex in 1 ... rhsChars.count {
                let temp = row[colIndex]
                let cost = lhsChars[rowIndex - 1] == rhsChars[colIndex - 1] ? 0 : 1
                row[colIndex] = min(row[colIndex] + 1, row[colIndex - 1] + 1, prev + cost)
                prev = temp
            }
        }
        return row[rhsChars.count]
    }
}

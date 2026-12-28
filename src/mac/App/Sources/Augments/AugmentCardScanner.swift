import CoreGraphics
import Foundation
import os
import OverlayKit
import Vision

/// Single-shot OCR scanner for the 3 ARAM: Mayhem augment cards using ScreenCaptureKit + Vision.
enum AugmentCardScanner {
    private static let logger = Logger(subsystem: "de.polleydigital.riftglass", category: "AugmentOCR")

    static func scan(gamePID: pid_t, board: AugmentBoard) async -> RecognizedAugmentOffer? {
        guard let image = await ScreenCapture.captureAugmentCards(gamePID: gamePID) else {
            logger.info("Card OCR capture returned nil")
            return nil
        }
        let observations = await recognizeText(in: image)
        guard !observations.isEmpty else { return nil }
        let offer = AugmentCardMatcher.match(observations: observations, board: board)
        if let offer {
            let names = offer.slots.map { $0?.entry.name ?? "–" }.joined(separator: " | ")
            logger.notice("Cards recognized: \(names, privacy: .public) reroll=\(offer.suggestReroll)")
        } else {
            logger.info("Card OCR saw \(observations.count) lines but matched < 2 augments")
        }
        return offer
    }

    private static func recognizeText(in image: CGImage) async -> [TextObservation] {
        await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.recognitionLanguages = ["de-DE", "en-US"]
            request.usesLanguageCorrection = false
            let handler = VNImageRequestHandler(cgImage: image, options: [:])
            do {
                try handler.perform([request])
            } catch {
                logger.notice("Vision OCR failed: \(error.localizedDescription, privacy: .public)")
                return []
            }
            return (request.results ?? []).compactMap { result -> TextObservation? in
                guard let candidate = result.topCandidates(1).first else { return nil }
                return TextObservation(
                    text: candidate.string,
                    midX: result.boundingBox.midX,
                    midY: result.boundingBox.midY
                )
            }
        }.value
    }
}

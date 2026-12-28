import CoreGraphics
import Foundation
import ScreenCaptureKit

/// Single-shot window capture for the ARAM: Mayhem augment card band (macOS 14+).
/// Never opens a recording stream; only takes one frame when a card offer appears or rerolls.
public enum ScreenCapture {
    public static var hasPermission: Bool {
        CGPreflightScreenCaptureAccess()
    }

    @discardableResult
    public static func requestPermission() -> Bool {
        CGRequestScreenCaptureAccess()
    }

    /// Captures the central band where League renders the 3 augment selection cards.
    public static func captureAugmentCards(gamePID: pid_t) async -> CGImage? {
        guard hasPermission, let content = try? await SCShareableContent.excludingDesktopWindows(
                  false,
                  onScreenWindowsOnly: true
              ),
              let window = content.windows
                  .filter(
                      {
                          $0.owningApplication?.processID == gamePID && $0.frame.width >= 400 && $0.frame.height >= 300
                      }
                  )
                  .max(by: { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height })
        else {
            return nil
        }
        let width = window.frame.width
        let height = window.frame.height
        let cropWidth = min(width, height * 1.02)
        let cropHeight = height * 0.52
        let sourceRect = CGRect(
            x: (width - cropWidth) / 2,
            y: height * 0.16,
            width: cropWidth,
            height: cropHeight
        )
        let filter = SCContentFilter(desktopIndependentWindow: window)
        let scale = max(1, CGFloat(filter.pointPixelScale))
        let config = SCStreamConfiguration()
        config.sourceRect = sourceRect
        config.width = max(1, Int((sourceRect.width * scale).rounded()))
        config.height = max(1, Int((sourceRect.height * scale).rounded()))
        config.showsCursor = false
        return try? await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
    }
}

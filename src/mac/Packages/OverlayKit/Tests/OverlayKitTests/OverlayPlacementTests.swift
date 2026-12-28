import CoreGraphics
@testable import OverlayKit
import Testing

struct OverlayPlacementTests {
    private let cards = OverlayPanel.Anchor.besideCentre(.left, clearHalfWidth: 0.5, gap: 24, centreY: 0.42)
    private let panel = CGSize(width: 250, height: 400)

    /// 3440 × 1440 (21:9, live game 2026-11-07): the cards span ±0.49 × height around the middle.
    @Test func sitsLeftOfTheCardsOnUltrawide() {
        let screen = CGRect(x: 0, y: 0, width: 3440, height: 1440)
        let origin = OverlayPanel.origin(for: cards, size: panel, in: screen)
        #expect(abs(origin.x + panel.width - (1720 - 720 - 24)) < 0.5)
        #expect(abs(origin.y + panel.height / 2 - 1440 * 0.58) < 0.5)
    }

    @Test func clampsToTheScreenOnNarrowDisplays() {
        let screen = CGRect(x: 0, y: 0, width: 1512, height: 982)
        let origin = OverlayPanel.origin(for: cards, size: panel, in: screen)
        #expect(origin.x == 16)
        // Taller than the screen allows: the top edge stays visible.
        let tall = CGSize(width: 250, height: 980)
        #expect(abs(OverlayPanel.origin(for: cards, size: tall, in: screen).y + tall.height - 966) < 0.5)
    }

    @Test func respectsSecondaryScreenOffsets() {
        let screen = CGRect(x: 3440, y: 200, width: 2560, height: 1440)
        let origin = OverlayPanel.origin(for: cards, size: panel, in: screen)
        #expect(abs(origin.x - (3440 + 1280 - 720 - 24 - 250)) < 0.5)
    }

    @Test func rightSideMirrorsAndClamps() {
        let right = OverlayPanel.Anchor.besideCentre(.right, clearHalfWidth: 0.5, gap: 24, centreY: 0.42)
        let wide = OverlayPanel.origin(for: right, size: panel, in: CGRect(x: 0, y: 0, width: 3440, height: 1440))
        #expect(abs(wide.x - (1720 + 720 + 24)) < 0.5)
        let narrow = OverlayPanel.origin(for: right, size: panel, in: CGRect(x: 0, y: 0, width: 1512, height: 982))
        #expect(abs(narrow.x - (1512 - 16 - 250)) < 0.5)
    }

    /// The stacked rank banner (≈ 180 × 300) and the augment list (250 × 434) must clear the cards
    /// (±0.486 × height, measured live) on 16:10, 16:9 and 21:9.
    @Test func cardSidePanelsClearTheCards() {
        let banner = CGSize(width: 180, height: 300), list = CGSize(width: 250, height: 434)
        let right = OverlayPanel.Anchor.besideCentre(.right, clearHalfWidth: 0.5, gap: 24, centreY: 0.42)
        for screen in [
            CGRect(x: 0, y: 0, width: 1512, height: 982),
            CGRect(x: 0, y: 0, width: 1920, height: 1080),
            CGRect(x: 0, y: 0, width: 3440, height: 1440)
        ] {
            let cardHalf = screen.height * 0.486
            let bannerX = OverlayPanel.origin(for: right, size: banner, in: screen).x
            #expect(bannerX >= screen.midX + cardHalf)
            #expect(bannerX + banner.width <= screen.maxX)
            let listX = OverlayPanel.origin(for: cards, size: list, in: screen).x
            #expect(listX + list.width <= screen.midX - cardHalf)
            #expect(listX >= screen.minX)
        }
    }

    @Test func centredAnchorsKeepTheirMeaning() {
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 1000)
        let size = CGSize(width: 200, height: 100)
        #expect(OverlayPanel.origin(for: .top(28), size: size, in: screen) == CGPoint(x: 400, y: 872))
        #expect(OverlayPanel.origin(for: .bottomFraction(0.2), size: size, in: screen) == CGPoint(x: 400, y: 200))
    }

    @Test func cardHeaderBarCentresAboveCardsAndClamps() {
        let anchor = OverlayPanel.Anchor.cardHeaderBar(clearHalfWidth: 0.5, topFraction: 0.175)
        let wide = CGRect(x: 0, y: 0, width: 3440, height: 1440)
        let wideSize = CGSize(width: 1400, height: 70)
        let wideOrigin = OverlayPanel.origin(for: anchor, size: wideSize, in: wide)
        #expect(abs(wideOrigin.x - (wide.midX - wideSize.width / 2)) < 0.5)
        #expect(abs(wideOrigin.y - (wide.maxY - wide.height * 0.175)) < 0.5)

        let narrow = CGRect(x: 0, y: 0, width: 1512, height: 982)
        let clampedOrigin = OverlayPanel.origin(for: anchor, size: CGSize(width: 1600, height: 70), in: narrow)
        #expect(clampedOrigin.x == 16)
    }

    @Test func plainTabRejectsCommandControlAndOption() {
        #expect(HotkeyMonitor.isPlainTab([]))
        #expect(HotkeyMonitor.isPlainTab(.maskShift))
        #expect(!HotkeyMonitor.isPlainTab(.maskCommand))
        #expect(!HotkeyMonitor.isPlainTab(.maskControl))
        #expect(!HotkeyMonitor.isPlainTab(.maskAlternate))
    }

    @MainActor
    @Test func configurableToggleKeyCodeTriggersOnToggle() {
        let monitor = HotkeyMonitor()
        #expect(monitor.toggleKeyCode == HotkeyMonitor.toggleKeyCode)
        var toggles = 0
        monitor.onToggle = { toggles += 1 }
        monitor.toggleKeyCode = 5 // G
        monitor.handle(.keyDown, keyCode: 0, isRepeat: false, flags: .maskAlternate)
        #expect(toggles == 0)
        monitor.handle(.keyDown, keyCode: 5, isRepeat: false, flags: .maskAlternate)
        #expect(toggles == 1)
    }
}

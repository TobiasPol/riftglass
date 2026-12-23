@testable import LeagueKit
import Testing

struct AugmentPickTrackerTests {
    @Test func firstPickAtMatchStartUntilFountainWindowEnds() {
        var tracker = AugmentPickTracker()
        #expect(tracker.update(level: 3, isDead: false, gameTime: 2)?.pick == 1)
        #expect(tracker.update(level: 3, isDead: false, gameTime: 60)?.pick == 1)
        #expect(tracker.update(level: 3, isDead: false, gameTime: 80) == nil)
        // Pick 1 counts as made; dying at level 5 owes nothing new.
        #expect(tracker.update(level: 5, isDead: true, gameTime: 200) == nil)
    }

    @Test func pickReachedAliveShowsOnDeathAndRespawn() {
        var tracker = AugmentPickTracker()
        _ = tracker.update(level: 3, isDead: false, gameTime: 1)
        _ = tracker.update(level: 3, isDead: false, gameTime: 90)
        #expect(tracker.update(level: 7, isDead: false, gameTime: 300) == nil) // in combat: no screen
        #expect(tracker.update(level: 7, isDead: true, gameTime: 310) == AugmentPickPrompt(
            pick: 2, available: 2, total: 4
        ))
        #expect(tracker.update(level: 7, isDead: false, gameTime: 330)?.pick == 2) // fountain after respawn
        #expect(tracker.update(level: 7, isDead: false, gameTime: 340)?.pick == 2)
        #expect(tracker.update(level: 7, isDead: false, gameTime: 346) == nil) // left the fountain
        #expect(tracker.update(level: 8, isDead: true, gameTime: 500) == nil)
    }

    @Test func stackedPicksAreReported() {
        var tracker = AugmentPickTracker()
        _ = tracker.update(level: 3, isDead: false, gameTime: 1)
        _ = tracker.update(level: 3, isDead: false, gameTime: 100)
        let prompt = tracker.update(level: 11, isDead: true, gameTime: 600)
        #expect(prompt == AugmentPickPrompt(pick: 2, available: 3, total: 4))
    }

    @Test func appStartedMidGameSkipsEarlierPicks() {
        var tracker = AugmentPickTracker()
        #expect(tracker.update(level: 9, isDead: true, gameTime: 700) == nil)
        _ = tracker.update(level: 9, isDead: false, gameTime: 720)
        _ = tracker.update(level: 9, isDead: false, gameTime: 800)
        #expect(tracker.update(level: 11, isDead: true, gameTime: 900)?.pick == 3)
    }

    @Test func levelFifteenIsTheLastPick() {
        var tracker = AugmentPickTracker()
        _ = tracker.update(level: 18, isDead: false, gameTime: 1500)
        #expect(tracker.update(level: 18, isDead: true, gameTime: 1600) == nil)
    }

    @Test func levelReachedAsWindowClosesStaysPending() {
        var tracker = AugmentPickTracker()
        _ = tracker.update(level: 3, isDead: false, gameTime: 1)
        _ = tracker.update(level: 3, isDead: false, gameTime: 100)
        #expect(tracker.update(level: 10, isDead: true, gameTime: 400)?.pick == 2)
        #expect(tracker.update(level: 10, isDead: false, gameTime: 420)?.pick == 2)
        #expect(tracker.update(level: 11, isDead: false, gameTime: 435) == nil) // window closes, level 11 arrives
        #expect(tracker.update(level: 11, isDead: true, gameTime: 600)?.pick == 3)
    }

    /// Live game 2026-11-07: level 7 reached 14 s after a respawn, the grace ended one second later.
    @Test func shortWindowLeavesPickPending() {
        var tracker = AugmentPickTracker()
        _ = tracker.update(level: 3, isDead: false, gameTime: 1)
        _ = tracker.update(level: 3, isDead: false, gameTime: 76)
        _ = tracker.update(level: 6, isDead: true, gameTime: 220)
        _ = tracker.update(level: 6, isDead: false, gameTime: 238)
        #expect(tracker.update(level: 7, isDead: false, gameTime: 252)?.pick == 2)
        #expect(tracker.update(level: 7, isDead: false, gameTime: 253) == nil)
        #expect(tracker.update(level: 7, isDead: true, gameTime: 302)?.pick == 2)
    }

    /// Review case: pick 3 arrives one second before the window closes – only pick 2 counts as made.
    @Test func eachPickNeedsItsOwnMinimumWindow() {
        var tracker = AugmentPickTracker()
        _ = tracker.update(level: 3, isDead: false, gameTime: 1)
        _ = tracker.update(level: 3, isDead: false, gameTime: 76)
        #expect(tracker.update(level: 10, isDead: true, gameTime: 400)?.pick == 2)
        #expect(tracker.update(level: 10, isDead: false, gameTime: 420)?.pick == 2)
        #expect(tracker.update(level: 11, isDead: false, gameTime: 434) == AugmentPickPrompt(
            pick: 2, available: 3, total: 4
        ))
        #expect(tracker.update(level: 11, isDead: false, gameTime: 435) == nil)
        #expect(tracker.update(level: 11, isDead: true, gameTime: 600)?.pick == 3)
    }

    @Test func listGoesAwayBeforeTheShopWindowEnds() {
        var tracker = AugmentPickTracker()
        _ = tracker.update(level: 3, isDead: false, gameTime: 1)
        #expect(tracker.isListDue)
        #expect(tracker.update(level: 3, isDead: false, gameTime: 46)?.pick == 1) // still pending …
        #expect(!tracker.isListDue) // … but no longer listed
        _ = tracker.update(level: 3, isDead: false, gameTime: 76)
        _ = tracker.update(level: 7, isDead: true, gameTime: 322)
        #expect(tracker.isListDue)
        _ = tracker.update(level: 7, isDead: true, gameTime: 366)
        #expect(tracker.isListDue)
        _ = tracker.update(level: 7, isDead: false, gameTime: 367)
        #expect(!tracker.isListDue)
        // The choice still counts as made once the window closes.
        #expect(tracker.update(level: 7, isDead: false, gameTime: 383) == nil)
        #expect(tracker.update(level: 8, isDead: true, gameTime: 400) == nil)
    }

    @Test func furtherChoicesExtendTheList() {
        var tracker = AugmentPickTracker()
        _ = tracker.update(level: 3, isDead: false, gameTime: 1)
        _ = tracker.update(level: 3, isDead: false, gameTime: 100)
        _ = tracker.update(level: 10, isDead: true, gameTime: 400)
        _ = tracker.update(level: 10, isDead: true, gameTime: 446)
        #expect(!tracker.isListDue)
        _ = tracker.update(level: 11, isDead: true, gameTime: 450) // reached while dead: back again
        #expect(tracker.isListDue)
        _ = tracker.update(level: 11, isDead: true, gameTime: 504)
        #expect(tracker.isListDue)
        _ = tracker.update(level: 11, isDead: true, gameTime: 505)
        #expect(!tracker.isListDue)
    }

    @Test func clickingTheCardHidesTheListButKeepsTheChoicePending() {
        var tracker = AugmentPickTracker()
        _ = tracker.update(level: 3, isDead: false, gameTime: 1)
        _ = tracker.update(level: 3, isDead: false, gameTime: 100)
        #expect(tracker.update(level: 7, isDead: true, gameTime: 322)?.pick == 2)
        tracker.cardClicked()
        #expect(!tracker.isListDue)
        #expect(tracker.update(level: 7, isDead: true, gameTime: 324)?.pick == 2)
        #expect(!tracker.isListDue)
        #expect(tracker.update(level: 7, isDead: false, gameTime: 340)?.pick == 2)
        #expect(tracker.update(level: 7, isDead: false, gameTime: 356) == nil)
        #expect(tracker.update(level: 11, isDead: true, gameTime: 500)?.pick == 3)
        #expect(tracker.isListDue) // clicks of the last window do not count
    }

    @Test func eachWaitingChoiceNeedsItsOwnClick() {
        var tracker = AugmentPickTracker()
        _ = tracker.update(level: 3, isDead: false, gameTime: 1)
        _ = tracker.update(level: 3, isDead: false, gameTime: 100)
        #expect(tracker.update(level: 11, isDead: true, gameTime: 600)?.pick == 2)
        tracker.cardClicked()
        #expect(tracker.isListDue)
        #expect(tracker.update(level: 11, isDead: true, gameTime: 601) == AugmentPickPrompt(
            pick: 3, available: 3, total: 4
        ))
        tracker.cardClicked()
        #expect(!tracker.isListDue)
    }

    @Test func choiceReachedAfterTheClickBringsTheListBack() {
        var tracker = AugmentPickTracker()
        _ = tracker.update(level: 3, isDead: false, gameTime: 1)
        _ = tracker.update(level: 3, isDead: false, gameTime: 100)
        _ = tracker.update(level: 10, isDead: true, gameTime: 400)
        tracker.cardClicked()
        #expect(tracker.update(level: 11, isDead: true, gameTime: 405)?.pick == 3)
        #expect(tracker.isListDue)
    }

    /// Timings of the live game on 2026-12-21: respawns at 230 and 715, levels 7 and 15 at 244 and 726.
    @Test(arguments: [(6, 225.0, 230.0, 244.0), (14, 683, 715, 726)])
    func levelReachedLateAfterRespawnDoesNotFlash(level: Int, death: Double, respawn: Double, levelUp: Double) {
        var tracker = AugmentPickTracker()
        _ = tracker.update(level: level, isDead: false, gameTime: 100) // earlier choices are made
        _ = tracker.update(level: level, isDead: true, gameTime: death)
        _ = tracker.update(level: level, isDead: false, gameTime: respawn)
        let prompt = tracker.update(level: level + 1, isDead: false, gameTime: levelUp)
        #expect(prompt != nil && !tracker.isListDue)
        #expect(tracker.update(level: level + 1, isDead: false, gameTime: respawn + 15) == nil)
        // Not lost: the next death offers it.
        #expect(tracker.update(level: level + 1, isDead: true, gameTime: levelUp + 70) == prompt)
        #expect(tracker.isListDue)
    }

    @Test func levelReachedRightAfterRespawnIsListed() {
        var tracker = AugmentPickTracker()
        _ = tracker.update(level: 6, isDead: false, gameTime: 100)
        _ = tracker.update(level: 6, isDead: true, gameTime: 200)
        _ = tracker.update(level: 6, isDead: false, gameTime: 220)
        #expect(tracker.update(level: 7, isDead: false, gameTime: 223)?.pick == 2)
        #expect(tracker.isListDue)
    }

    /// Live game 2026-12-22 (Jax): level 11 at 497 right after a respawn, no card clicked, dead again at 545.
    @Test func leavingTheFountainWithoutAClickKeepsTheChoice() {
        var tracker = AugmentPickTracker()
        _ = tracker.update(level: 10, isDead: false, gameTime: 400)
        _ = tracker.update(level: 10, isDead: true, gameTime: 467)
        _ = tracker.update(level: 10, isDead: false, gameTime: 492)
        #expect(tracker.update(level: 11, isDead: false, gameTime: 497)?.pick == 3)
        #expect(tracker.isListDue)
        var picked = tracker
        #expect(tracker.update(level: 11, isDead: false, gameTime: 507) == nil)
        #expect(tracker.update(level: 12, isDead: true, gameTime: 545)?.pick == 3)
        #expect(tracker.isListDue)
        // The same visit with a click: made, nothing to show at the next death.
        picked.cardClicked()
        #expect(picked.update(level: 11, isDead: false, gameTime: 507) == nil)
        #expect(picked.update(level: 12, isDead: true, gameTime: 545) == nil)
    }

    /// Live game 2026-12-22 (Vel'Koz): rerolled after 8 s, picked after 35 s.
    @Test func rerollRestartsTheTime() {
        var tracker = AugmentPickTracker()
        _ = tracker.update(level: 10, isDead: false, gameTime: 400)
        _ = tracker.update(level: 11, isDead: true, gameTime: 502)
        _ = tracker.update(level: 11, isDead: true, gameTime: 537)
        #expect(tracker.isListDue)
        tracker.cardRerolled()
        _ = tracker.update(level: 11, isDead: true, gameTime: 581)
        #expect(tracker.isListDue)
        _ = tracker.update(level: 11, isDead: true, gameTime: 582)
        #expect(!tracker.isListDue)
        // Brought back with ⌥A after the time ran out: the click still counts for the choice.
        tracker.cardClicked()
        #expect(tracker.update(level: 11, isDead: false, gameTime: 583)?.pick == 3)
        #expect(!tracker.isListDue)
    }
}

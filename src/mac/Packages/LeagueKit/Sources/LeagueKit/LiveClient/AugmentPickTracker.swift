import Foundation

/// A pending ARAM: Mayhem augment choice the overlay should accompany.
public struct AugmentPickPrompt: Equatable, Sendable {
    /// 1-based number of the oldest choice not yet covered (1…4).
    public let pick: Int
    /// Choices reached so far; more than `pick` when several stacked up while alive.
    public let available: Int
    public let total: Int

    public init(pick: Int, available: Int, total: Int) {
        self.pick = pick
        self.available = available
        self.total = total
    }
}

/// Decides when the in-game augment list is useful, from Live Client data only.
///
/// Neither the LCU nor the Live Client report the offered or chosen augments (docs/SPIKE.md), so the
/// tracker approximates the selection screen: a choice is owed once the champion reaches one of
/// `pickLevels`, and the screen can only open while the player may shop – dead, in the fountain at
/// match start, or shortly after respawning. When such a shop window closes, a choice counts as made if a
/// card was clicked for it, or – should the click have been missed – if it was open for `unclickedWindow`.
/// Holding Tab shows the list regardless.
public struct AugmentPickTracker: Equatable, Sendable {
    /// Riot: first augment at match start (ARAM starts at level 3), more at 7, 11 and 15.
    public static let pickLevels = [3, 7, 11, 15]
    /// Game seconds after the start during which the player is in the fountain.
    public static let startWindow: Double = 75
    /// Seconds after a respawn the player is still in the fountain.
    public static let respawnGrace: Double = 15
    /// With less time than this left to pick, the list does not come up.
    public static let minimumWindow: Double = 5
    /// Without a click a choice only counts as made after this long. More than `respawnGrace`: players walk
    /// out of the fountain without picking (live 2026-12-22, the choice was missing at the next death).
    public static let unclickedWindow: Double = 20
    /// Seconds the list waits for a click on a card, from the last reroll on. Picks took 19–35 s in live
    /// games; a limit is still needed, as a click can be missed.
    public static let displayTime: Double = 45
    /// Extra seconds for each further choice waiting in the same window.
    public static let displayTimePerExtraPick: Double = 10

    /// Whether the list should still be up for the current prompt. Display only: a choice whose time
    /// ran out stays pending until its shop window closes.
    public private(set) var isListDue = false

    private var covered = 0
    /// Choices waiting in the current shop window, and how many cards were clicked in it.
    private var waiting = 0
    private var clicked = 0
    /// Game time of the last snapshot, and of the last click on a card or reroll in this window.
    private var now: Double = 0
    private var lastClickAt: Double?
    private var wasDead = false
    private var respawnedAt: Double?
    /// Game time each choice (1-based) was first shown in the current shop window.
    private var shownSince: [Int: Double] = [:]
    private var started = false

    public init() {}

    /// The player clicked a selection card: with one choice waiting the list is done, with several the
    /// next three cards come up. The choice itself stays pending until its shop window closes, so the list
    /// can be brought back if the click was for a Stat Anvil shard.
    public mutating func cardClicked() {
        guard clicked < waiting else { return }
        clicked += 1
        lastClickAt = now
        isListDue = clicked < waiting
    }

    /// The player rerolled a card, so they are still choosing: the time starts again.
    public mutating func cardRerolled() {
        lastClickAt = now
    }

    /// Feed every Live Client snapshot; returns the prompt to show, nil to hide.
    public mutating func update(level: Int, isDead: Bool, gameTime: Double) -> AugmentPickPrompt? {
        now = gameTime
        let available = Self.pickLevels.filter { $0 <= level }.count
        if !started {
            started = true
            // App started mid-game: earlier choices were made without us.
            if gameTime >= Self.startWindow {
                covered = available
            }
        }
        if wasDead, !isDead {
            respawnedAt = gameTime
        }
        wasDead = isDead
        let canShop = isDead || gameTime < Self.startWindow
            || respawnedAt.map { gameTime - $0 < Self.respawnGrace } == true
        if !shownSince.isEmpty, !canShop {
            closeWindow()
        }
        guard canShop, available > covered else {
            isListDue = false
            return nil
        }
        for pick in covered + 1 ... available where shownSince[pick] == nil {
            shownSince[pick] = gameTime
        }
        updateDisplay(isDead: isDead, gameTime: gameTime)
        let pick = min(covered + 1 + clicked, available)
        return AugmentPickPrompt(pick: pick, available: available, total: Self.pickLevels.count)
    }

    /// Choices count as made in order. A level reached on the very snapshot that closes the window was
    /// never shown and stays pending.
    private mutating func closeWindow() {
        while let since = shownSince[covered + 1], clicked > 0 || now - since >= Self.unclickedWindow {
            covered += 1
            clicked = max(0, clicked - 1)
        }
        shownSince = [:]
        waiting = 0
        clicked = 0
        lastClickAt = nil
    }

    /// Decides whether the list is up. A level reached at the very end of the respawn grace leaves no time
    /// to pick: the list would only flash up on the way back into the fight (1–4 s, live 2026-12-21).
    private mutating func updateDisplay(isDead: Bool, gameTime: Double) {
        let windowEnd = isDead ? .infinity : max(Self.startWindow, (respawnedAt ?? 0) + Self.respawnGrace)
        let choices = shownSince.values.filter { windowEnd - $0 >= Self.minimumWindow }
        waiting = choices.count
        // Counted from the latest choice: one reached while dead brings the list back.
        guard let latest = choices.max(), clicked < waiting else {
            isListDue = false
            return
        }
        let limit = Self.displayTime + Double(waiting - 1) * Self.displayTimePerExtraPick
        isListDue = gameTime - max(latest, lastClickAt ?? latest) < limit
    }
}

import LeagueKit
import StatsKit
import SwiftUI

/// Shown while Tab is held: both teams with ranks, plus the player's own CS and build progress.
/// No `Material` blur in game (GPU cost); a solid translucent background instead.
struct TabOverlayView: View {
    let coordinator: InGameCoordinator
    var compactSide = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let snapshot = coordinator.snapshot {
                content(snapshot)
            } else {
                Text("Waiting for live game data…")
                    .font(.reading)
                    .foregroundStyle(Palette.secondaryText)
                    .frame(maxWidth: .infinity, minHeight: 56)
            }
            footer
        }
        .padding(SheetMetrics.margin)
        .frame(width: compactSide ? 480 : 620)
        .sheet()
        .overlay(
            RoundedRectangle(cornerRadius: SheetMetrics.cornerRadius, style: .continuous)
                .strokeBorder(Palette.line)
        )
    }

    /// 16:9: teams first, like League's own board. 21:9: League's board sits beside, so the player's
    /// own numbers lead and the teams close the column.
    @ViewBuilder
    private func content(_ snapshot: LiveGameSnapshot) -> some View {
        if !compactSide {
            TeamsTable(snapshot: snapshot, coordinator: coordinator)
        }
        if let me = snapshot.me, hasMetrics(me: me, snapshot: snapshot) {
            // The own row lies on the raised plane, as everywhere in the app.
            MyGameRow(me: me, snapshot: snapshot, coordinator: coordinator)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(Palette.raised, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        let timers = coordinator.settings.objectiveTimersEnabled
            ? ObjectiveTimerTracker.activeTimers(
                from: snapshot.events,
                players: snapshot.players,
                at: snapshot.stats.gameTime
            )
            : []
        if !timers.isEmpty {
            ObjectivesBar(timers: timers, gameTime: snapshot.stats.gameTime)
        }
        // ARAM: Mayhem – always reachable, also when the automatic list guessed the timing wrong.
        if let board = coordinator.augmentBoard, !board.isEmpty {
            AugmentColumnsView(
                board: board,
                limit: compactSide ? 4 : 5,
                icons: coordinator.champSelect.icons,
                iconSize: 20
            )
        }
        if compactSide {
            TeamsTable(snapshot: snapshot, coordinator: coordinator)
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 8) {
            Rectangle().fill(Palette.line).frame(height: 1).accessibilityHidden(true)
            Text("Ranks: OP.GG. \(Disclaimer.short)")
                .font(.note)
                .foregroundStyle(Palette.tertiaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func hasMetrics(me: LivePlayer, snapshot: LiveGameSnapshot) -> Bool {
        let hasCS = InGameAnalysis.csPerMinute(me, gameTime: snapshot.stats.gameTime) != nil
        let hasPlan = coordinator.itemPlan(for: me) != nil
        let hasGold = coordinator.settings.goldEstimateEnabled
            && coordinator.champSelect.staticData?.itemPrices != nil
            && snapshot.laneOpponent(of: me) != nil
        return hasCS || hasPlan || hasGold
    }
}

private struct MyGameRow: View {
    let me: LivePlayer
    let snapshot: LiveGameSnapshot
    let coordinator: InGameCoordinator

    private var plan: ItemPlan? {
        coordinator.itemPlan(for: me)
    }

    var body: some View {
        HStack(alignment: .top, spacing: 22) {
            if let cs = InGameAnalysis.csPerMinute(me, gameTime: snapshot.stats.gameTime) {
                metric(
                    "CS/min",
                    value: cs.formatted(.number.precision(.fractionLength(1))),
                    detail: InGameAnalysis.csBenchmark(for: me)
                        .map { String(localized: "Guide value \($0.formatted())") },
                    good: InGameAnalysis.csBenchmark(for: me).map { cs >= $0 }
                )
            }
            if coordinator.settings.goldEstimateEnabled, let prices = coordinator.champSelect.staticData?.itemPrices,
               let diff = InGameAnalysis.laneGoldDifference(for: me, in: snapshot, prices: prices) {
                metric(
                    "Item gold vs. lane",
                    value: diff.formatted(.number.sign(strategy: .always(includingZero: false))),
                    detail: String(localized: "Estimate from visible items"),
                    good: diff >= 0
                )
            }
            if let plan {
                let progress = InGameAnalysis.buildProgress(owned: me.items, plan: plan)
                metric("Build", value: "\(progress.done)/\(progress.total)", detail: nextItemName, good: nil)
            }
            Spacer(minLength: 0)
        }
    }

    private var nextItemName: String? {
        guard let itemID = plan.flatMap({ InGameAnalysis.nextItem(owned: me.items, plan: $0) }),
              let data = coordinator.champSelect.staticData,
              let name = data.itemsById[itemID]?.name
        else { return nil }
        if let active = snapshot.activePlayer,
           let needed = InGameAnalysis.goldNeeded(
               for: itemID,
               currentGold: active.currentGold,
               owned: me.items,
               prices: data.itemPrices,
               recipes: data.itemRecipes
           ) {
            return needed == 0
                ? String(localized: "Next: \(name) (Ready)")
                : String(localized: "Next: \(name) (\(needed)g)")
        }
        return String(localized: "Next: \(name)")
    }

    private func metric(_ title: LocalizedStringKey, value: String, detail: String?, good: Bool?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.label).foregroundStyle(Palette.secondaryText).lineLimit(1)
            Text(value).font(.figure(24))
                .foregroundStyle(good.map { $0 ? Palette.favour : Palette.against } ?? Palette.text)
                .lineLimit(1)
            if let detail {
                Text(detail).font(.note).foregroundStyle(Palette.tertiaryText)
                    .lineLimit(1).truncationMode(.tail)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Champion icon by Data Dragon key, from the shared icon cache.
struct ChampionIcon: View {
    let key: String
    let champSelect: ChampSelectCoordinator
    let size: CGFloat

    var body: some View {
        if let data = champSelect.staticData, let champion = data.champion(key: key) {
            IconView(
                url: champSelect.dataDragon.championIconURL(champion, version: data.version),
                icons: champSelect.icons,
                size: size
            )
        } else {
            IconView.missing(size: size)
        }
    }
}

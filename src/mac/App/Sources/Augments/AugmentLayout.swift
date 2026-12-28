import DataKit
import Foundation

/// How the in-game augment list uses the free space beside League's selection cards: up to four
/// columns on a wide screen, one on a laptop. The more augments are listed, the likelier one of the
/// three offered cards is among them (four of 79 Gold ones: 15 %; forty: 88 %).
struct AugmentLayout: Equatable {
    struct Section: Equatable, Identifiable {
        let rarity: AugmentRarity
        let entries: [AugmentBoard.Entry]
        /// The second column of one rarity leaves its title line empty.
        let continues: Bool

        var id: String {
            "\(rarity.rawValue)-\(continues)"
        }
    }

    static let rowHeight: CGFloat = 23
    static let gutter: CGFloat = 14
    /// Half the width of League's cards and the gap to them, as fraction of the height and points.
    static let clearHalfWidth: CGFloat = 0.5
    static let gap: CGFloat = 24
    /// OP.GG's tiers worth looking for; weaker augments are left out even when there is room.
    static let weakestTier = 2

    /// Title and footnote of the panel, its margins and one rarity title.
    private static let chromeHeight: CGFloat = 116
    private static let columnWidths: ClosedRange<CGFloat> = 165 ... 215
    private static let singleColumnWidth: CGFloat = 218

    enum ClickTarget {
        case card, reroll
    }

    /// What a click hit on League's selection screen: a card (live screenshots 2026-11-07: ±0.49 × height
    /// around the middle, 18 % to 66 % from the top) or the row of reroll buttons below, one per card
    /// (13 clicks in live games on 2026-12-22, all 70 % to 72 % from the top).
    static func clickTarget(_ point: CGPoint, screen: CGRect) -> ClickTarget? {
        let position = cardPosition(of: point, screen: screen)
        guard abs(position.x) <= 0.49 else { return nil }
        switch position.y {
        case 0.18 ... 0.66: return .card
        case 0.68 ... 0.74: return .reroll
        default: return nil
        }
    }

    /// Where a point lies relative to the cards, in screen heights: right of the middle, below the top.
    static func cardPosition(of point: CGPoint, screen: CGRect) -> CGPoint {
        CGPoint(x: (point.x - screen.midX) / screen.height, y: (screen.maxY - point.y) / screen.height)
    }

    /// Clicks this soon after the list came up still belong to the fight (live 2026-12-21: one 2 s after
    /// dying hid the list, and the player had to bring it back).
    static let clickGrace: Duration = .seconds(3)

    let columnWidth: CGFloat
    let columns: [[Section]]
    /// Every augment up to `weakestTier` is listed – so one that is missing is a weaker one.
    let isComplete: Bool

    /// Whether any listed augment matches `condition` – the footnote only explains marks that are there.
    func lists(where condition: (AugmentBoard.Entry) -> Bool) -> Bool {
        columns.joined().contains { $0.entries.contains(where: condition) }
    }

    var width: CGFloat {
        CGFloat(columns.count) * columnWidth + CGFloat(max(0, columns.count - 1)) * Self.gutter
    }

    static func make(board: AugmentBoard, screen: CGSize) -> AugmentLayout {
        let free = screen.width / 2 - screen.height * clearHalfWidth - gap - 16 - 2 * SheetMetrics.margin
        // Cap the fallback side list to 2 columns so it stays compact even on 21:9 ultrawides.
        let fitting = min(2, Int((free + gutter) / (columnWidths.lowerBound + gutter)))
        let rows = max(6, Int((screen.height * 0.6 - chromeHeight) / rowHeight))
        let groups = grouped(board.columns, columns: max(1, fitting))
        let columns = groups.flatMap { group in
            sections(for: group, rows: min(rows, fitting >= board.columns.count ? 20 : 26))
        }
        let count = CGFloat(columns.count)
        let shared = (free - (count - 1) * gutter) / max(1, count)
        let listed = columns.joined().reduce(0) { $0 + $1.entries.count }
        let strong = board.columns.reduce(0) { $0 + candidates($1).count }
        return AugmentLayout(
            columnWidth: columns.count == 1 ? singleColumnWidth : min(columnWidths.upperBound, shared.rounded(.down)),
            columns: columns,
            isComplete: listed == strong
        )
    }

    /// Rarities that share `span` columns.
    private struct Group {
        var rarities: [AugmentBoard.Column]
        var span = 1
    }

    /// With room to spare the rarity with the most augments gets a second column; without, the others
    /// share one.
    private static func grouped(_ rarities: [AugmentBoard.Column], columns: Int) -> [Group] {
        guard let largest = rarities.max(by: { candidates($0).count < candidates($1).count }) else { return [] }
        if columns >= rarities.count {
            return rarities.map { rarity in
                Group(rarities: [rarity], span: rarity == largest && columns > rarities.count ? 2 : 1)
            }
        }
        guard columns > 1 else { return [Group(rarities: rarities)] }
        return [Group(rarities: rarities.filter { $0 != largest }), Group(rarities: [largest])]
    }

    private static func sections(for group: Group, rows: Int) -> [[Section]] {
        if let rarity = group.rarities.first, group.rarities.count == 1 {
            let entries = candidates(rarity).prefix(rows * group.span)
            return stride(from: 0, to: max(1, entries.count), by: rows).map { start in
                [Section(
                    rarity: rarity.rarity,
                    entries: Array(entries.dropFirst(start).prefix(rows)),
                    continues: start > 0
                )]
            }
        }
        let titles = group.rarities.count - 1 // the first one is part of the chrome
        let each = (rows - titles) / group.rarities.count
        return [group.rarities.map { rarity in
            Section(rarity: rarity.rarity, entries: Array(candidates(rarity).prefix(each)), continues: false)
        }]
    }

    /// The augments worth listing; a rarity without any strong one still shows its best few.
    private static func candidates(_ column: AugmentBoard.Column) -> [AugmentBoard.Entry] {
        let strong = column.entries.filter { $0.stat.tier <= weakestTier }
        return strong.isEmpty ? Array(column.entries.prefix(3)) : strong
    }
}

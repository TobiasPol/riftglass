import DataKit
import Foundation
@testable import Riftglass
import StatsKit
import Testing

struct AugmentBoardTests {
    @Test func groupsSortsDeduplicatesAndDropsUnknownRarities() throws {
        let iconOPGG = try #require(URL(string: "https://op.gg/aug1.png"))
        let iconCDragon = try #require(URL(string: "https://cdragon.org/aug1.png"))
        let stats = [
            AugmentStat(id: 10, name: "Slow Prism", tier: 2, popularity: 0.1, rarity: .prismatic, iconURL: iconOPGG),
            AugmentStat(id: 11, name: "Top Prism", tier: 0, popularity: 0.2, rarity: .prismatic, iconURL: iconOPGG),
            AugmentStat(id: 11, name: "Dup Prism", tier: 1, popularity: 0.1, rarity: .prismatic, iconURL: iconOPGG),
            AugmentStat(id: 20, name: "Gold One", tier: 1, popularity: 0.1, rarity: nil, iconURL: iconOPGG),
            AugmentStat(id: 30, name: "Orphan", tier: 1, popularity: 0.1, rarity: nil, iconURL: iconOPGG)
        ]
        let catalog: [Int: AugmentInfo] = [
            11: AugmentInfo(id: 11, name: "Localized Prism", rarity: .prismatic, iconURL: iconCDragon),
            20: AugmentInfo(id: 20, name: "Gold Localized", rarity: .gold, iconURL: nil)
        ]
        let board = AugmentBoard.make(championId: 103, stats: stats, catalog: catalog)
        #expect(board.columns.map(\.rarity) == [.prismatic, .gold])
        #expect(board.columns[0].entries.map(\.id) == [11, 10])
        #expect(board.columns[0].entries[0].name == "Localized Prism")
        #expect(board.columns[0].entries[0].iconURL == iconCDragon)
        #expect(board.columns[1].entries.map(\.id) == [20])
        #expect(board.columns[1].entries[0].iconURL == iconOPGG)
    }

    @Test func ownPicksOnlyReorderWithinATier() {
        let stats = [(1, 0, 3.0), (2, 1, 3.0), (3, 1, 2.0), (4, 1, 1.0), (5, 5, 1.0)].map {
            AugmentStat(id: $0.0, name: "\($0.0)", tier: $0.1, popularity: $0.2, rarity: .gold)
        }
        let board = AugmentBoard.make(championId: 1, stats: stats, catalog: [:])
        let own = board.personalised(pickCounts: [4: 3, 3: 1, 5: 9, 99: 4])
        #expect(own.columns[0].entries.map(\.id) == [1, 4, 3, 2, 5])
        #expect(own.columns[0].entries.map(\.timesPicked) == [0, 3, 1, 0, 9])
        // New counts replace the old ones instead of adding up.
        #expect(own.personalised(pickCounts: [:]) == board)
    }
}

struct AugmentLayoutTests {
    /// 48 Prismatic, 79 Gold and 45 Silver augments, as in the live game of 2026-12-21.
    private static func board(strong: [Int] = [26, 44, 22]) -> AugmentBoard {
        let sizes: [(AugmentStat.Rarity, Int)] = [(.prismatic, 48), (.gold, 79), (.silver, 45)]
        let stats = sizes.enumerated().flatMap { offset, size in
            (0 ..< size.1).map { index in
                AugmentStat(
                    id: offset * 1000 + index, name: "\(index)", tier: index < strong[offset] ? 1 : 4,
                    popularity: Double(100 - index), rarity: size.0
                )
            }
        }
        return AugmentBoard.make(championId: 13, stats: stats, catalog: [:])
    }

    private static func listed(_ layout: AugmentLayout, _ rarity: AugmentRarity) -> Int {
        layout.columns.joined().filter { $0.rarity == rarity }.reduce(0) { $0 + $1.entries.count }
    }

    @Test func ultrawideCapsFallbackListToTwoColumns() {
        let layout = AugmentLayout.make(board: Self.board(), screen: CGSize(width: 3440, height: 1440))
        #expect(layout.columns.count == 2)
        #expect(layout.columns.map { $0.map(\.rarity) } == [[.prismatic, .silver], [.gold]])
        #expect(Self.listed(layout, .gold) == 26)
        #expect(Self.listed(layout, .prismatic) == 12)
        #expect(!layout.isComplete)
    }

    @Test(arguments: [(3440.0, 1440.0), (2560, 1440), (1920, 1080), (5120, 1440)])
    func staysClearOfTheCards(width: Double, height: Double) {
        let layout = AugmentLayout.make(board: Self.board(), screen: CGSize(width: width, height: height))
        let free = width / 2 - height * AugmentLayout.clearHalfWidth - AugmentLayout.gap
        #expect(layout.width + 2 * SheetMetrics.margin <= free)
    }

    @Test func clicksAreToldApart() {
        let screen = CGRect(x: 100, y: 50, width: 3440, height: 1440) // not at the origin: second display
        func hit(_ horizontal: CGFloat, _ fromTop: CGFloat) -> AugmentLayout.ClickTarget? {
            AugmentLayout.clickTarget(
                CGPoint(x: screen.midX + horizontal * 1440, y: screen.maxY - fromTop * 1440), screen: screen
            )
        }
        #expect(hit(0, 0.42) == .card && hit(-0.45, 0.2) == .card && hit(0.45, 0.65) == .card)
        // Reroll clicks of the live games on 2026-12-22.
        #expect(hit(0, 0.71) == .reroll && hit(0.36, 0.70) == .reroll && hit(-0.33, 0.72) == .reroll)
        #expect(hit(-0.55, 0.42) == nil) // the list itself
        #expect(hit(0, 0.1) == nil && hit(0.16, 0.98) == nil) // HUD, ability bar
    }

    @Test func laptopStacksAllRaritiesInOneColumn() {
        let layout = AugmentLayout.make(board: Self.board(), screen: CGSize(width: 1512, height: 982))
        #expect(layout.columns.map { $0.map(\.rarity) } == [[.prismatic, .gold, .silver]])
        #expect(AugmentRarity.allCases.allSatisfy { Self.listed(layout, $0) >= 5 })
    }

    @Test func weakAugmentsAreLeftOutAndTheListSaysSo() {
        let layout = AugmentLayout.make(
            board: Self.board(strong: [8, 12, 0]),
            screen: CGSize(width: 3440, height: 1440)
        )
        #expect(layout.isComplete)
        #expect(Self.listed(layout, .gold) == 12)
        #expect(Self.listed(layout, .silver) == 3) // none is strong: the best few instead of nothing
    }
}

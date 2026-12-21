import DataKit
import LeagueKit
import StatsKit
import SwiftUI

/// Shown left of League's selection cards while an augment choice is likely open
/// (`AugmentPickTracker`) or pinned with ⌥A – one narrow column, rarities stacked, so it fits beside
/// the cards also on 16:10. Static OP.GG tier list only – the offered cards are not read; several
/// options per rarity, no win rates (Riot policy, docs/COMPLIANCE.md).
struct AugmentOverlayView: View {
    let board: AugmentBoard
    /// Nil when pinned with the toggle shortcut without a pending choice.
    let prompt: AugmentPickPrompt?
    let icons: IconCache
    var shortcutLabel: String = "⌥A"

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            header
            ForEach(board.columns) { column in
                RarityLabel(rarity: column.rarity).padding(.top, 6)
                ForEach(column.entries.prefix(4)) { entry in
                    AugmentRow(entry: entry, icons: icons, iconSize: 20)
                }
            }
            Text("OP.GG tier list, \(shortcutLabel) hides it")
                .font(.note).foregroundStyle(Palette.tertiaryText)
                .padding(.top, 4)
        }
        .padding(SheetMetrics.margin)
        .frame(width: 250)
        .sheet()
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            if let prompt {
                Text("Augment choice \(prompt.pick)/\(prompt.total)").font(.name(18))
                if prompt.available > prompt.pick {
                    Text("+\(prompt.available - prompt.pick) pending")
                        .font(.label).foregroundStyle(Palette.facet)
                }
            } else {
                Text("Strong augments").font(.name(18))
            }
        }
    }
}

/// Icon, OP.GG tier and name of one augment.
struct AugmentRow: View {
    let entry: AugmentBoard.Entry
    let icons: IconCache
    let iconSize: CGFloat

    var body: some View {
        HStack(spacing: 6) {
            if let url = entry.iconURL {
                IconView(url: url, icons: icons, size: iconSize)
            }
            TierBadge(stat: entry.stat)
            Text(entry.name).font(.reading).lineLimit(1)
            Spacer(minLength: 0)
        }
    }
}

/// One column per rarity (Prismatic, Gold, Silver), best first within each.
struct AugmentColumnsView: View {
    let board: AugmentBoard
    let limit: Int
    let icons: IconCache
    let iconSize: CGFloat

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ForEach(board.columns) { column in
                VStack(alignment: .leading, spacing: 5) {
                    RarityLabel(rarity: column.rarity)
                    ForEach(column.entries.prefix(limit)) { entry in
                        AugmentRow(entry: entry, icons: icons, iconSize: iconSize)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

struct RarityLabel: View {
    let rarity: AugmentRarity

    var body: some View {
        Text(title).font(.name(14)).foregroundStyle(color)
    }

    private var title: String {
        switch rarity {
        case .prismatic: String(localized: "Prismatic")
        case .gold: String(localized: "Gold")
        case .silver: String(localized: "Silver")
        }
    }

    private var color: Color {
        switch rarity {
        case .prismatic: Color(red: 0.86, green: 0.62, blue: 0.98)
        case .gold: Color(red: 0.95, green: 0.78, blue: 0.38)
        case .silver: Color(red: 0.78, green: 0.82, blue: 0.86)
        }
    }
}

/// OP.GG's tier of the augment on this champion: S, then 1 (strong) to 5 (weak).
struct TierBadge: View {
    let stat: AugmentStat

    var body: some View {
        Text(stat.tierLabel)
            .font(.figure(13))
            .frame(width: 18, height: 18)
            .background(fill, in: RoundedRectangle(cornerRadius: 3))
            .foregroundStyle(stat.tier <= 1 ? Palette.onFacet : Palette.text)
            .help(String(localized: "OP.GG tier"))
    }

    /// One ramp from the brightest facet into the sheet: brighter is stronger.
    private var fill: Color {
        switch stat.tier {
        case ...0: Palette.facet
        case 1: Palette.favour
        case 2: Color(red: 0.180, green: 0.443, blue: 0.522)
        default: Palette.raised
        }
    }
}

/// Champ select (ARAM: Mayhem): the top options per rarity, as a preview of the in-game list.
struct AugmentsCard: View {
    let board: AugmentBoard
    let icons: IconCache

    var body: some View {
        SheetSection("Strong augments") {
            ForEach(board.columns) { column in
                RarityLabel(rarity: column.rarity).padding(.top, 2)
                ForEach(column.entries.prefix(3)) { entry in
                    AugmentRow(entry: entry, icons: icons, iconSize: 20)
                }
            }
            SheetNote("Runes are disabled in Mayhem. In game the list appears at every augment choice.")
        }
    }
}

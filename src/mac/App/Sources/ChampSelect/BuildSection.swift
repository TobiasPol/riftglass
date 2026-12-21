import DataKit
import StatsKit
import SwiftUI

/// The shown build option – runes, spells and items in buying order – with a tab per option.
struct BuildSection: View {
    let build: BuildOption
    let coordinator: ChampSelectCoordinator
    let select: (String) -> Void

    private var data: StaticData? {
        coordinator.staticData
    }

    var body: some View {
        let options = coordinator.displayedBuilds
        SheetSection("Build", raised: true) {
            if options.count > 1 {
                TabStrip(values: options.map(\.id), selection: build.id, title: title, select: select)
            }
            if let stats = build.stats {
                statsLine(stats)
            }
            HStack(spacing: 3) {
                ForEach(Array(build.runes.perkIds.prefix(6).enumerated()), id: \.offset) { index, perkId in
                    runeIcon(perkId, size: index == 0 ? 30 : 21)
                }
                ForEach(Array(build.runes.perkIds.dropFirst(6).prefix(3).enumerated()), id: \.offset) { _, shardId in
                    shardIcon(shardId)
                }
                Spacer(minLength: 6)
                ForEach(Array(build.summonerSpells.enumerated()), id: \.offset) { _, spellId in spellIcon(spellId) }
            }
            FlowLayout {
                ForEach(build.itemBlocks, id: \.title) { block in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(BuildText.blockTitle(block.title)).font(.note).foregroundStyle(Palette.secondaryText)
                        HStack(spacing: 2) {
                            ForEach(Array(block.itemIds.enumerated()), id: \.offset) { _, itemId in itemIcon(itemId) }
                        }
                    }
                }
            }
            if !build.skillOrder.isEmpty {
                skillOrder
            }
        }
    }

    private func title(_ id: String) -> String {
        guard id == coordinator.briefing.matchup?.build?.id, let opponent = coordinator.briefing.opponent else {
            return String(localized: "General")
        }
        return String(localized: "Against \(coordinator.name(of: opponent.championId))")
    }

    /// One letter per level; the ultimate stands out, so the levels are easy to count.
    private var skillOrder: some View {
        HStack(spacing: 0) {
            Text("Skills").font(.note).foregroundStyle(Palette.secondaryText).padding(.trailing, 8)
            ForEach(Array(build.skillOrder.prefix(15).enumerated()), id: \.offset) { _, key in
                Text(verbatim: key).font(.figure(13))
                    .foregroundStyle(key == "R" ? Palette.facet : Palette.secondaryText)
                    .frame(width: 16)
            }
        }
    }

    /// OP.GG's numbers describe the core item path, not the champion as a whole.
    private func statsLine(_ stats: BuildOption.Stats) -> some View {
        let games = stats.games.formatted(.number.notation(.compactName))
        return HStack(alignment: .firstTextBaseline, spacing: 5) {
            Text(stats.winRate.formatted(.percent.precision(.fractionLength(1))))
                .font(.figure(15)).foregroundStyle(Palette.winRate(stats.winRate))
            Group {
                if let pickRate = stats.pickRate {
                    Text("with these core items, \(games) games, picked \(percent(pickRate))")
                } else {
                    Text("with these core items, \(games) games")
                }
            }
            .font(.label).foregroundStyle(Palette.secondaryText).lineLimit(1)
        }
    }

    @ViewBuilder
    private func runeIcon(_ id: Int, size: CGFloat) -> some View {
        if let rune = data?.runesById[id] {
            IconView(url: coordinator.dataDragon.runeIconURL(rune.icon), icons: coordinator.icons, size: size)
                .help(rune.name)
        } else {
            IconView.missing(size: size)
        }
    }

    @ViewBuilder
    private func shardIcon(_ id: Int) -> some View {
        if let shard = StatShard.shard(id) {
            IconView(
                url: coordinator.dataDragon.runeIconURL(shard.iconPath),
                icons: coordinator.icons,
                size: 16
            )
            .clipShape(Circle())
            .help(shard.name)
        } else {
            IconView.missing(size: 16)
                .clipShape(Circle())
        }
    }

    @ViewBuilder
    private func spellIcon(_ id: Int) -> some View {
        if let data, let spell = data.spellsById[id] {
            IconView(
                url: coordinator.dataDragon.spellIconURL(spell, version: data.version),
                icons: coordinator.icons,
                size: 24
            )
            .help(spell.name)
        } else {
            IconView.missing(size: 24)
        }
    }

    @ViewBuilder
    private func itemIcon(_ id: Int) -> some View {
        if let data {
            IconView(
                url: coordinator.dataDragon.itemIconURL(id, version: data.version),
                icons: coordinator.icons,
                size: 24
            )
            .help(data.itemsById[id]?.name ?? "Item \(id)")
        } else {
            IconView.missing(size: 24)
        }
    }
}

/// Imports the shown build; stays at the bottom of the panel, whatever is scrolled into view.
struct ImportBar: View {
    let build: BuildOption
    let coordinator: ChampSelectCoordinator

    var body: some View {
        let canImportRunes = coordinator.mode.usesRunePages
        let canSetSpells = build.validSpells != nil
        let canImportItems = !build.itemBlocks.isEmpty && coordinator.mode.itemSetMapId != nil
        HStack(spacing: 6) {
            Button { coordinator.importAll(build) } label: {
                Text("Import all").frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!canImportRunes && !canSetSpells && !canImportItems)
            Group {
                Button("Runes") { coordinator.importRunes(build) }.disabled(!canImportRunes)
                Button("Spells") { coordinator.setSpells(build) }.disabled(!canSetSpells)
                Button("Items") { coordinator.importItemSet(build) }.disabled(!canImportItems)
            }
            .buttonStyle(QuietButtonStyle())
        }
        .disabled(isRunning)
    }

    private var isRunning: Bool {
        if case .running = coordinator.actionState {
            return true
        }
        return false
    }
}

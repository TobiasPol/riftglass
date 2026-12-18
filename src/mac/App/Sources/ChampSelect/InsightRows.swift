import DataKit
import StatsKit
import SwiftUI

/// A row with a fixed caption column, so the rows of a card line up.
struct InsightRow<Content: View>: View {
    let title: LocalizedStringKey
    /// Multi-line content (keycap rows) aligns to the top, so the caption sits with its first line.
    var topAligned = false
    @ViewBuilder let content: Content

    var body: some View {
        HStack(alignment: topAligned ? .top : .center, spacing: 6) {
            Text(title).font(.system(size: 10)).foregroundStyle(Palette.secondaryText)
                .frame(width: InsightRowMetrics.captionWidth, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, topAligned ? 2 : 0)
            content
            Spacer(minLength: 0)
        }
    }
}

enum InsightRowMetrics {
    /// Fits "Schwach gegen" and "Max-Reihenfolge" at 10 pt on two lines at most.
    static let captionWidth: CGFloat = 64
}

/// A key as on the keyboard: Q, W, E, R – or a summoner spell / basic attack in a combo.
struct Keycap: View {
    let label: String

    /// `A` is OP.GG's basic attack – not a key, so it is drawn hollow.
    private var isBasicAttack: Bool {
        label.uppercased() == "A"
    }

    var body: some View {
        Text(verbatim: label)
            .font(.system(size: label.count > 1 ? 9 : 10, weight: .bold, design: .rounded))
            .foregroundStyle(isBasicAttack ? Palette.secondaryText : Palette.text)
            .padding(.horizontal, label.count > 1 ? 4 : 0)
            .frame(minWidth: 17, minHeight: 17)
            .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(isBasicAttack ? Color.clear : Palette.accent.opacity(0.16))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .strokeBorder(isBasicAttack ? Palette.hairline : Palette.accent.opacity(0.55))
            )
            // A slightly heavier bottom edge reads as a key, not a tag.
            .overlay(alignment: .bottom) {
                Capsule().fill(Palette.accent.opacity(isBasicAttack ? 0 : 0.45)).frame(height: 1.5)
                    .padding(.horizontal, 3)
            }
            .help(isBasicAttack ? String(localized: "Basic attack") : "")
    }
}

/// Abilities in max order, each key with its name underneath once Data Dragon's detail is loaded.
struct SkillPriorityRow: View {
    let priority: [String]
    let detail: ChampionDetail?

    var body: some View {
        InsightRow(title: "Max order", topAligned: true) {
            ForEach(Array(priority.enumerated()), id: \.offset) { index, key in
                if index > 0 {
                    // Centred on the keycaps (17 pt), not on the names below them.
                    Image(systemName: "chevron.right").font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(Palette.tertiaryText)
                        .frame(height: 17)
                }
                VStack(spacing: 2) {
                    Keycap(label: key)
                    if let name = detail?.abilityName(key) {
                        Text(name).font(.system(size: 9)).foregroundStyle(Palette.secondaryText)
                            .multilineTextAlignment(.center).lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

/// OP.GG's combos (`E + Q + W + A`) as rows of keycaps; the first three.
struct ComboRows: View {
    let combos: [String]

    var body: some View {
        InsightRow(title: "Combos", topAligned: true) {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(combos.prefix(3).enumerated()), id: \.offset) { _, combo in
                    HStack(spacing: 3) {
                        ForEach(Array(Self.steps(combo).enumerated()), id: \.offset) { _, step in
                            Keycap(label: step)
                        }
                    }
                }
            }
        }
    }

    /// `"R+A+W"` and `"E + Q"` alike; empty steps are dropped.
    static func steps(_ combo: String) -> [String] {
        combo.split(separator: "+").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }
}

/// Three lane opponents with the own win rate against them; ones already in the enemy team stand out.
struct MatchupIconsRow: View {
    let title: LocalizedStringKey
    let picks: [CounterPick]
    let coordinator: ChampSelectCoordinator
    /// Whether these are matchups the own champion wins (colours the enemy marker).
    let strong: Bool

    var body: some View {
        if !picks.isEmpty {
            let enemies = Set(coordinator.visibleEnemyIds)
            InsightRow(title: title) {
                ForEach(picks.prefix(3)) { pick in
                    entry(pick, isEnemy: enemies.contains(pick.id))
                }
            }
        }
    }

    private var tint: Color {
        strong ? Palette.positive : Palette.negative
    }

    private func entry(_ pick: CounterPick, isEnemy: Bool) -> some View {
        HStack(spacing: 4) {
            ChampionIcon(key: coordinator.key(of: pick.id), champSelect: coordinator, size: 20)
                .overlay(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .strokeBorder(tint, lineWidth: isEnemy ? 1.5 : 0)
                )
            Text(percent(1 - pick.winRate)).font(
                .system(size: 10, weight: isEnemy ? .semibold : .regular)
                    .monospacedDigit()
            )
            .foregroundStyle(isEnemy ? tint : Palette.secondaryText)
        }
        .frame(width: 66, alignment: .leading)
        .help(help(pick, isEnemy: isEnemy))
    }

    private func help(_ pick: CounterPick, isEnemy: Bool) -> String {
        let name = coordinator.name(of: pick.id), games = pick.games.formatted()
        let line = String(localized: "Your win rate vs. \(name): \(percent(1 - pick.winRate)) (\(games) games)")
        return isEnemy ? String(localized: "\(line) – in the enemy team") : line
    }
}

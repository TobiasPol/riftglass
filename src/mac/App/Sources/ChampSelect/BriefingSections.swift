import DataKit
import StatsKit
import SwiftUI

/// The lane matchup in words; the head-to-head win rate is in the panel's header.
struct MatchupSection: View {
    let coordinator: ChampSelectCoordinator

    var body: some View {
        if let opponent = coordinator.briefing.opponent, let matchup = coordinator.briefing.matchup {
            SheetSection(title: Text("Against \(coordinator.name(of: opponent.championId))")) {
                HStack(alignment: .top, spacing: 14) {
                    if let side = matchup.laneAdvantage {
                        Figure(value: name(side, opponent), caption: "wins lane", color: color(side), size: 15)
                    }
                    if let side = matchup.soloKillAdvantage {
                        Figure(value: name(side, opponent), caption: "gets solo kills", color: color(side), size: 15)
                    }
                    if let style = matchup.playStyle {
                        Figure(value: Self.playStyle(style), caption: "play style", size: 15)
                    }
                    if matchup.winRate != nil {
                        Figure(value: matchup.games.formatted(), caption: "games", size: 15)
                    }
                }
                if let tip = matchup.tip {
                    Text(tip).font(.reading).lineSpacing(1.5).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func name(_ side: MatchupBrief.Side, _ opponent: LaneAssigner.Assignment) -> String {
        side == .me ? coordinator.championName ?? "" : coordinator.name(of: opponent.championId)
    }

    private func color(_ side: MatchupBrief.Side) -> Color {
        side == .me ? Palette.favour : Palette.against
    }

    static func playStyle(_ value: String) -> String {
        switch value.lowercased() {
        case "even": String(localized: "even")
        case "aggressive": String(localized: "aggressive")
        case "passive", "defensive": String(localized: "defensive")
        default: value
        }
    }
}

struct TeamCompSection: View {
    let briefing: ChampSelectBriefing

    var body: some View {
        SheetSection("Teams") {
            row("Your team", briefing.ally)
            row("Enemy", briefing.enemy)
            ForEach(Array(briefing.hints.enumerated()), id: \.offset) { _, hint in
                Text(Self.text(hint)).font(.reading).fixedSize(horizontal: false, vertical: true)
            }
            SheetNote("Estimated from Riot's champion ratings.")
        }
    }

    private func row(_ title: LocalizedStringKey, _ team: TeamProfile) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 10) {
                Text(title).font(.label)
                Spacer(minLength: 0)
                if let share = team.physicalShare {
                    Text("\(percent(share)) physical").foregroundStyle(Palette.physical)
                    Text("\(percent(1 - share)) magic").foregroundStyle(Palette.magic)
                }
                Text("Frontline \(team.frontline)").foregroundStyle(Palette.secondaryText)
            }
            .font(.note.monospacedDigit())
            DamageBar(physicalShare: team.physicalShare)
        }
    }

    static func text(_ hint: CompHint) -> String {
        switch hint {
        case let .enemyMostlyPhysical(share):
            String(localized: "Enemy ~\(percent(share)) physical – armor is an option.")
        case let .enemyMostlyMagic(share):
            String(localized: "Enemy ~\(percent(share)) magic – magic resist is an option.")
        case let .manyEnemyAssassins(count):
            String(localized: "\(count) enemy assassins – defensive items are an option.")
        case .noAllyFrontline:
            String(localized: "Little frontline on your team – a sturdy pick or build is an option.")
        case let .allyMostlyPhysical(share):
            String(
                localized: "Your team ~\(percent(share)) physical – magic damage would be harder to itemize against."
            )
        case let .allyMostlyMagic(share):
            String(
                localized: "Your team ~\(percent(share)) magic – physical damage would be harder to itemize against."
            )
        case let .manyEnemyFrontliners(count):
            String(localized: "\(count) durable enemies – penetration or %-health damage is an option.")
        }
    }
}

/// Physical against magic share; empty without data.
private struct DamageBar: View {
    let physicalShare: Double?

    var body: some View {
        GeometryReader { proxy in
            HStack(spacing: 2) {
                if let share = physicalShare {
                    Palette.physical.frame(width: max(0, proxy.size.width - 2) * share)
                    Palette.magic
                } else {
                    Palette.line
                }
            }
        }
        .frame(height: 4)
        .accessibilityHidden(true)
    }
}

func percent(_ value: Double) -> String {
    value.formatted(.percent.precision(.fractionLength(0)))
}

extension ChampSelectCoordinator {
    func name(of championId: Int) -> String {
        staticData?.champion(championId)?.name ?? "Champion \(championId)"
    }

    /// Data Dragon key for `ChampionIcon`; empty (→ placeholder icon) when unknown.
    func key(of championId: Int) -> String {
        staticData?.champion(championId)?.id ?? ""
    }
}

import StatsKit
import SwiftUI

/// Ban options while the own ban is open, pick options until the own lock-in, then the own
/// champion's duo statistics with the team. Always several options with their reasons – the
/// player decides (docs/COMPLIANCE.md).
struct DraftSection: View {
    let coordinator: ChampSelectCoordinator

    var body: some View {
        let draft = coordinator.draft
        if !draft.bans.isEmpty {
            SheetSection("Ban options") {
                ForEach(draft.bans) { DraftOptionRow(option: $0, coordinator: coordinator, isBan: true) }
                SheetNote("Likely enemy picks that are strong – options, not a recommendation.")
            }
        }
        if !draft.picks.isEmpty {
            SheetSection(pickTitle(draft.role)) {
                opponentLine(draft)
                ForEach(draft.picks.prefix(draft.bans.isEmpty ? 5 : 3)) {
                    DraftOptionRow(option: $0, coordinator: coordinator, isBan: false)
                }
                SheetNote(Self.pickNote)
            }
        }
    }

    private static let pickNote: LocalizedStringKey = """
    Ranked by lane strength, matchup, synergy, team fit and your mastery – options, not a recommendation.
    """

    private func pickTitle(_ role: Role?) -> LocalizedStringKey {
        guard let role else { return "Pick options" }
        return "Pick options for \(role.displayName)"
    }

    private func opponentLine(_ draft: DraftAdvice) -> some View {
        Text(opponentText(draft.opponent)).font(.label).foregroundStyle(Palette.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func opponentText(_ opponent: LaneAssigner.Assignment?) -> String {
        guard let opponent else {
            return String(localized: "Lane opponent not picked yet – safe options rank by strength and team.")
        }
        let name = coordinator.name(of: opponent.championId)
        if opponent.isRevealed {
            return String(localized: "Against \(name)")
        }
        return String(localized: "Against \(name) (likely)")
    }
}

private struct DraftOptionRow: View {
    let option: DraftOption
    let coordinator: ChampSelectCoordinator
    let isBan: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            ChampionIcon(key: coordinator.key(of: option.id), champSelect: coordinator, size: 32)
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(coordinator.name(of: option.id)).font(.name(15)).lineLimit(1)
                    if !isBan, option.id == coordinator.championId {
                        Text("hovered").font(.note).foregroundStyle(Palette.facet)
                    }
                    Spacer(minLength: 4)
                    if let winRate = option.winRate {
                        Text(percent(winRate)).font(.figure(15))
                    }
                }
                Text(reasons).font(.label).lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// The three weightiest reasons, coloured by their effect (bans: neutral, the counter stands out).
    private var reasons: AttributedString {
        var result = AttributedString()
        for (index, scored) in option.reasons.prefix(3).enumerated() {
            if index > 0 {
                var separator = AttributedString("\u{2003}")
                separator.foregroundColor = Palette.tertiaryText
                result.append(separator)
            }
            // Lines break between reasons, not inside one.
            let text = DraftReasonText.text(scored.reason, coordinator: coordinator)
            var part = AttributedString(text.replacingOccurrences(of: " ", with: "\u{00A0}"))
            part.foregroundColor = color(scored)
            result.append(part)
        }
        return result
    }

    private func color(_ scored: ScoredReason) -> Color {
        if isBan {
            if case .countersYourPick = scored.reason {
                return Palette.against
            }
            return Palette.secondaryText
        }
        if scored.impact >= 0.25 {
            return Palette.favour
        }
        return scored.impact <= -0.25 ? Palette.against : Palette.secondaryText
    }
}

struct TeamSynergySection: View {
    let coordinator: ChampSelectCoordinator
    let synergies: [TeamSynergy]

    var body: some View {
        SheetSection("Synergy with your team") {
            ForEach(synergies) { duo in
                HStack(spacing: 10) {
                    ChampionIcon(key: coordinator.key(of: duo.allyId), champSelect: coordinator, size: 24)
                    Text(coordinator.name(of: duo.allyId)).font(.name(15)).lineLimit(1)
                    Spacer(minLength: 4)
                    Text("\(duo.games.formatted()) games").font(.note.monospacedDigit())
                        .foregroundStyle(Palette.tertiaryText)
                    Text(percent(duo.winRate)).font(.figure(15))
                        .foregroundStyle(Palette.winRate(duo.winRate))
                        .frame(width: 38, alignment: .trailing)
                }
            }
        }
    }
}

/// Neutral wording of a reason ("an option", never "you should").
enum DraftReasonText {
    @MainActor
    static func text(_ reason: DraftReason, coordinator: ChampSelectCoordinator) -> String {
        switch reason {
        case let .meta(tier, _):
            tier.map { String(localized: "Tier \($0)") } ?? String(localized: "Lane statistics")
        case let .laneMatchup(opponentId, winRate, _):
            String(localized: "\(percent(winRate)) vs. \(coordinator.name(of: opponentId))")
        case let .synergy(allyId, winRate, _):
            String(localized: "\(percent(winRate)) with \(coordinator.name(of: allyId))")
        case let .countersYourPick(yourChampionId, winRate, _):
            String(localized: "Beats your \(coordinator.name(of: yourChampionId)) (\(percent(winRate)))")
        case let .presence(pickRate, banRate):
            String(localized: "Picked \(percent(pickRate)), banned \(percent(banRate))")
        default:
            fixedText(reason)
        }
    }

    /// Reasons without champion names.
    private static func fixedText(_ reason: DraftReason) -> String {
        switch reason {
        case .addsMagicDamage: String(localized: "Adds magic damage")
        case .addsPhysicalDamage: String(localized: "Adds physical damage")
        case .addsFrontline: String(localized: "Adds frontline")
        case let .comfort(points):
            String(localized: "Your champion (\(points.formatted(.number.notation(.compactName))) mastery)")
        case .unfamiliar: String(localized: "Little mastery")
        case .inYourLane: String(localized: "Your lane")
        default: ""
        }
    }
}

extension Role {
    var displayName: String {
        switch self {
        case .top: String(localized: "Top")
        case .jungle: String(localized: "Jungle")
        case .middle: String(localized: "Mid")
        case .bottom: String(localized: "Bot")
        case .utility: String(localized: "Support")
        }
    }
}

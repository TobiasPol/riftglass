import DataKit
import LeagueKit
import StatsKit
import SwiftUI

/// Content of the docked champ-select panel: who plays whom on top, the details scrolling below, the
/// import always in reach at the bottom.
struct ChampSelectView: View {
    let coordinator: ChampSelectCoordinator
    /// Chosen build tab; nil shows the first one.
    @State private var selectedBuildID: String?

    private var shownBuild: BuildOption? {
        let builds = coordinator.displayedBuilds
        return builds.first { $0.id == selectedBuildID } ?? builds.first
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            DuelHeader(coordinator: coordinator)
            if coordinator.mode.hasLanes {
                TabStrip(
                    values: Role.allCases,
                    selection: coordinator.manualRole ?? coordinator.role,
                    title: \.displayName,
                    select: coordinator.selectRole
                )
                .padding(.horizontal, SheetMetrics.margin - 6)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 18) { content }
                    .padding(.vertical, 12)
            }
            .scrollIndicators(.never)
            Rectangle().fill(Palette.line).frame(height: 1)
            footer
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .sheet()
        .onChange(of: coordinator.settings.briefingEnabled) { _, _ in coordinator.updateBriefing() }
    }

    /// What is decided next comes first: bans and picks while they are open, then the build.
    @ViewBuilder
    private var content: some View {
        let showsDraft = coordinator.settings.draftOptionsEnabled
        let showsBriefing = coordinator.settings.briefingEnabled
        if showsDraft {
            DraftSection(coordinator: coordinator)
            BenchCard(coordinator: coordinator)
        }
        builds
        if showsBriefing {
            MatchupSection(coordinator: coordinator)
        }
        if coordinator.championId != nil, let insight = coordinator.insight {
            ChampionInsightCard(coordinator: coordinator, insight: insight)
        }
        if showsDraft, !coordinator.draft.teamSynergies.isEmpty {
            TeamSynergySection(coordinator: coordinator, synergies: coordinator.draft.teamSynergies)
        }
        if showsBriefing {
            if !coordinator.briefing.enemy.isEmpty {
                TeamCompSection(briefing: coordinator.briefing)
            }
            ChampionTipsCard(coordinator: coordinator)
        }
    }

    @ViewBuilder
    private var builds: some View {
        if coordinator.championId == nil {
            message(String(localized: "Pick or hover a champion to see build options."))
        } else if coordinator.isLoadingBuilds {
            ProgressView().controlSize(.small).frame(maxWidth: .infinity)
        } else {
            // Augments come from another OP.GG source than builds; either may be missing.
            if let board = coordinator.augmentBoard, !board.isEmpty {
                AugmentsCard(board: board, icons: coordinator.icons)
            }
            if coordinator.buildsFailed {
                message(String(localized: "OP.GG could not be reached. Riftglass tries again shortly."))
                Button("Try again") { coordinator.retryBuilds() }
                    .buttonStyle(QuietButtonStyle())
                    .padding(.horizontal, SheetMetrics.margin)
            } else if let build = shownBuild {
                BuildSection(build: build, coordinator: coordinator) { selectedBuildID = $0 }
            } else {
                message(Self.emptyText(for: coordinator.mode))
            }
        }
    }

    static func emptyText(for mode: GameMode) -> String {
        switch mode {
        case .arena, .brawl, .swarm, .nexusBlitz, .unknown:
            String(localized: """
            Riftglass has no build data for \(mode.displayName) (OP.GG only covers Ranked, Flex and ARAM).
            """)
        case .leagueClassic:
            String(localized: "League Classic uses old runes, masteries and items – Riftglass imports nothing here.")
        default:
            String(localized: "No builds available – OP.GG has no data for this champion here.")
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 8) {
            ActionStatusView(state: coordinator.actionState)
            if coordinator.championId != nil, !coordinator.isLoadingBuilds, let build = shownBuild {
                ImportBar(build: build, coordinator: coordinator)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text("Statistics: OP.GG. Tips and artwork: Riot Games.")
                Text(Disclaimer.short).fixedSize(horizontal: false, vertical: true)
            }
            .font(.note)
            .foregroundStyle(Palette.tertiaryText)
        }
        .padding(.horizontal, SheetMetrics.margin)
        .padding(.vertical, 10)
    }

    private func message(_ text: String) -> some View {
        Text(text)
            .font(.reading)
            .foregroundStyle(Palette.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, SheetMetrics.margin)
    }
}

private struct ActionStatusView: View {
    let state: ChampSelectCoordinator.ActionState

    var body: some View {
        switch state {
        case .idle:
            EmptyView()
        case let .running(text):
            Label { Text(text) } icon: { ProgressView().controlSize(.mini) }
                .font(.label)
        case let .done(text):
            Label(text, systemImage: "checkmark")
                .font(.label).foregroundStyle(Palette.favour)
        case let .failed(text):
            Label(text, systemImage: "exclamationmark.triangle.fill")
                .font(.label).foregroundStyle(Palette.against)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

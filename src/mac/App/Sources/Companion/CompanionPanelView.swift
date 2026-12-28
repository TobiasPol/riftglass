import LeagueKit
import OverlayKit
import SwiftUI

/// Root view hosted inside the docked companion panel across Lobby, Champ Select and Post-Game.
/// The chrome (top bar, collapsed tab, status dot) lives in `CompanionChrome.swift`.
struct CompanionPanelView: View {
    let model: AppModel

    var body: some View {
        if model.isPanelEffectivelyCollapsed {
            CollapsedEdgeHandle(model: model)
        } else {
            VStack(spacing: 0) {
                CompanionChromeBar(model: model)
                Rectangle().fill(Palette.line).frame(height: 1)
                content
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .clientEdgeHairline(dockedRight: model.isDockedRight)
            .sheet()
        }
    }

    @ViewBuilder
    private var content: some View {
        switch model.mode {
        case .champSelect:
            ChampSelectView(coordinator: model.champSelect)
        case .postGame:
            CompanionPostGameView(model: model)
        default:
            CompanionLobbyView(model: model)
        }
    }
}

private struct CompanionLobbyView: View {
    let model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                if let game = model.inGame.lastGame {
                    LastGameView(game: game, champSelect: model.champSelect)
                }
                if model.settings.recentGames.count > 1 {
                    RecentGamesView(games: model.settings.recentGames, champSelect: model.champSelect)
                        .padding(.horizontal, SheetMetrics.margin)
                } else if model.inGame.lastGame == nil {
                    SheetSection("Recent games") {
                        SheetNote("Finished games appear here with their KDA and build.")
                    }
                }
                quickSettings
            }
            .padding(.bottom, 16)
        }
        .scrollIndicators(.never)
    }

    private var header: some View {
        HStack(spacing: 10) {
            RiftMark().frame(height: 30).opacity(model.isLCUConnected ? 1 : 0.55)
            VStack(alignment: .leading, spacing: 1) {
                Text("Riftglass").font(.name(20))
                HStack(spacing: 6) {
                    StatusDot(isConnected: model.isLCUConnected).accessibilityHidden(true)
                    Text(queueLabel).font(.label).foregroundStyle(Palette.secondaryText).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, SheetMetrics.margin)
        .padding(.top, 14)
    }

    private var quickSettings: some View {
        let settings = Bindable(model.settings)
        return SheetSection("Quick settings", raised: true) {
            VStack(alignment: .leading, spacing: 9) {
                QuickToggle(isOn: settings.autoImportItemSet) { Text("Auto-import item sets") }
                QuickToggle(isOn: settings.autoImportRunes) { Text("Auto-import runes & spells") }
                QuickToggle(isOn: settings.augmentOverlayEnabled) {
                    Text("Mayhem augment overlay (\(model.settings.toggleShortcutLabel))")
                }
                .onChange(of: model.settings.augmentOverlayEnabled) { _, _ in
                    model.inGame.applySettingsChanged()
                }
            }
        }
    }

    private var queueLabel: String {
        if let queue = model.champSelect.queue {
            return queue.displayName
        }
        return model.isLCUConnected
            ? String(localized: "Connected to the client")
            : String(localized: "Connecting to the client …")
    }
}

private struct CompanionPostGameView: View {
    let model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let game = model.inGame.lastGame {
                    LastGameView(game: game, champSelect: model.champSelect)
                } else {
                    SheetSection("Post-Game") {
                        HStack(spacing: 8) {
                            ProgressView().controlSize(.small)
                            Text("Waiting for match summary …")
                                .font(.reading)
                                .foregroundStyle(Palette.secondaryText)
                        }
                    }
                    .padding(.top, 14)
                }
                if model.settings.recentGames.count > 1 {
                    RecentGamesView(games: model.settings.recentGames, champSelect: model.champSelect)
                        .padding(.horizontal, SheetMetrics.margin)
                }
            }
            .padding(.bottom, 16)
        }
        .scrollIndicators(.never)
    }
}

/// Label on the left, switch flush right – the same row as the menu bar's toggle.
private struct QuickToggle<Content: View>: View {
    let isOn: Binding<Bool>
    @ViewBuilder let label: Content

    var body: some View {
        Toggle(isOn: isOn) {
            label
                .font(.reading)
                .foregroundStyle(Palette.text)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .toggleStyle(.switch)
        .controlSize(.mini)
    }
}

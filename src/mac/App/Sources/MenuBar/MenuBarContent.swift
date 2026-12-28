import LeagueKit
import SwiftUI

struct MenuBarContent: View {
    let model: AppModel
    let updater: Updater
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if let game = model.inGame.lastGame {
                LastGameView(game: game, champSelect: model.champSelect)
            }
            VStack(alignment: .leading, spacing: 14) {
                if model.settings.recentGames.count > 1 {
                    RecentGamesView(games: model.settings.recentGames, champSelect: model.champSelect)
                }
                Toggle(isOn: Bindable(model.settings).augmentOverlayEnabled) {
                    Text("ARAM: Mayhem – augment overlay (\(model.settings.toggleShortcutLabel))")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .toggleStyle(.switch)
                .controlSize(.mini)
                .font(.reading)
                .onChange(of: model.settings.augmentOverlayEnabled) { _, _ in
                    model.inGame.applySettingsChanged()
                }
                buttons
                Text(Disclaimer.short).font(.note).foregroundStyle(Palette.tertiaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(SheetMetrics.margin)
        }
        .frame(width: 320)
        .background(Palette.ground)
        .foregroundStyle(Palette.text)
        .environment(\.colorScheme, .dark)
        // Champion names and artwork; otherwise only loaded once the League client runs.
        .task {
            if !model.settings.recentGames.isEmpty {
                model.champSelect.prepare()
            }
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            RiftMark().frame(height: 28).opacity(model.mode == .dormant ? 0.55 : 1)
            VStack(alignment: .leading, spacing: 0) {
                Text("Riftglass").font(.name(18))
                Text(statusText).font(.label).foregroundStyle(Palette.secondaryText)
                if let error = model.setupError {
                    Text(error).font(.label).foregroundStyle(Palette.against)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            Button("Quit") { NSApplication.shared.terminate(nil) }.buttonStyle(QuietButtonStyle())
        }
        .padding(.horizontal, SheetMetrics.margin)
        .padding(.vertical, 12)
    }

    private var buttons: some View {
        HStack(spacing: 6) {
            Button("Settings …") { WindowFront.openSettings(using: openSettings) }
            Button("Setup") { WindowFront.open(OnboardingView.windowID, using: openWindow) }
            Button("Updates") { updater.checkForUpdates() }
        }
        .buttonStyle(QuietButtonStyle())
    }

    private var statusText: String {
        switch model.mode {
        case .dormant: String(localized: "League is not running")
        case .client:
            if model.isLCUConnected {
                String(localized: "Connected to the client")
            } else {
                String(localized: "Connecting to the client …")
            }
        case .champSelect: String(localized: "Champ Select: \(model.champSelect.queue?.displayName ?? "…")")
        case .inGame: inGameStatus
        case .postGame: String(localized: "After the game")
        }
    }

    private var inGameStatus: String {
        guard model.inGame.snapshot != nil else { return String(localized: "Game loading …") }
        let mode = model.inGame.queue?.displayName ?? String(localized: "In game")
        return String(localized: "\(mode), hold Tab for the overlay")
    }
}

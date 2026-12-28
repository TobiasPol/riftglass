import OverlayKit
import SwiftUI

struct ChampSelectSettingsSections: View {
    let model: AppModel
    @Bindable var settings: AppSettings

    var body: some View {
        Section("Companion panel") {
            Toggle("Dock companion in lobby & post-game", isOn: $settings.companionAlwaysDocked)
                .onChange(of: settings.companionAlwaysDocked) { _, _ in model.updateDockSettings() }
            Picker("Panel side", selection: $settings.panelDockEdge) {
                Text("Automatic").tag(DockEdge.auto)
                Text("Right").tag(DockEdge.right)
                Text("Left").tag(DockEdge.left)
            }
            .onChange(of: settings.panelDockEdge) { _, _ in model.updateDockSettings() }
        }
        Section("Import after lock-in") {
            Toggle("Import item set automatically after lock-in", isOn: $settings.autoImportItemSet)
            Toggle("Import runes & spells automatically", isOn: $settings.autoImportRunes)
            SettingsNote("""
            The game mode is detected (Ranked, ARAM, ARAM: Mayhem, Arena, URF …). The first option for that \
            mode is imported; Riftglass only changes its own rune pages and item sets.
            """)
        }
        Section("Shown in the panel") {
            Toggle("Matchup briefing (lane opponent, teams, champion tips)", isOn: $settings.briefingEnabled)
            Toggle("Pick & ban options (counters, synergies, your mastery)", isOn: $settings.draftOptionsEnabled)
            SettingsNote("""
            Only uses champions you can see in champ select. Enemy lanes are estimated from OP.GG \
            statistics. Pick and ban options are ranked from OP.GG statistics and your own mastery – \
            several options, never chosen for you.
            """)
        }
    }
}

struct InGameSettingsSections: View {
    let model: AppModel
    @Bindable var settings: AppSettings

    private var regionBinding: Binding<String> {
        Binding(
            get: { settings.manualRegion ?? "" },
            set: { settings.manualRegion = $0.isEmpty ? nil : $0 }
        )
    }

    var body: some View {
        Section("Input Monitoring") { InputMonitoringStep() }
        tabOverlay
        skillHint
        augments
    }

    private var tabOverlay: some View {
        Section("Tab overlay") {
            Toggle("Tab overlay (ranks, CS/min, build progress)", isOn: $settings.tabOverlayEnabled)
                .onChange(of: settings.tabOverlayEnabled) { _, _ in model.inGame.applySettingsChanged() }
            Toggle("Show objective respawn timers (Dragon, Baron, Inhib)", isOn: $settings.objectiveTimersEnabled)
            Toggle("Load ranks from OP.GG", isOn: $settings.ranksEnabled)
                .onChange(of: settings.ranksEnabled) { _, _ in model.inGame.applySettingsChanged() }
            SettingsNote("Sends the Riot IDs of the players in your current game to OP.GG.")
            Picker("Region", selection: regionBinding) {
                Text("Automatic").tag("")
                ForEach(AppSettings.knownRegions, id: \.self) { region in
                    Text(region).tag(region)
                }
            }
            .onChange(of: settings.manualRegion) { _, _ in model.inGame.refreshRanksForCurrentRegion() }
            Toggle("Item gold estimate per lane (experimental)", isOn: $settings.goldEstimateEnabled)
            SettingsNote("Only from visible items. Whether Riot allows this is unclear – so it is off by default.")
        }
    }

    private var skillHint: some View {
        Section("Skill point hint") {
            Toggle("Skill point hint (which ability to level next)", isOn: $settings.skillOverlayEnabled)
                .onChange(of: settings.skillOverlayEnabled) { _, _ in model.inGame.applySettingsChanged() }
            HStack {
                Slider(value: $settings.skillOverlayOffset, in: 0.10 ... 0.40, step: 0.02) {
                    Text("Skill hint height")
                }
                Text("\(Int((settings.skillOverlayOffset * 100).rounded()))%")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .frame(width: 38, alignment: .trailing)
            }
            .onChange(of: settings.skillOverlayOffset) { _, _ in model.inGame.updatePreviewOffset() }
            Button("Preview overlays (5 s)") { model.inGame.previewOverlays() }
                .disabled(model.inGame.isRunning)
            Toggle("Show next-item ready hint in fountain", isOn: $settings.shopReadyHintEnabled)
                .onChange(of: settings.shopReadyHintEnabled) { _, _ in model.inGame.applySettingsChanged() }
        }
    }

    private var augments: some View {
        Section("ARAM: Mayhem") {
            Toggle("ARAM: Mayhem – augment list at every augment choice", isOn: $settings.augmentOverlayEnabled)
                .onChange(of: settings.augmentOverlayEnabled) { _, _ in model.inGame.applySettingsChanged() }
            Toggle("Live highlight offered augment cards (OCR)", isOn: $settings.augmentCardScanEnabled)
                .onChange(of: settings.augmentCardScanEnabled) { _, _ in model.inGame.applySettingsChanged() }
            ScreenRecordingStep()
            Picker("Augment overlay shortcut", selection: $settings.augmentToggleKeyCode) {
                ForEach(ToggleShortcut.allCases) { shortcut in
                    Text(shortcut.label).tag(shortcut.rawValue)
                }
            }
            .onChange(of: settings.augmentToggleKeyCode) { _, _ in model.inGame.updateHotkeySettings() }
            SettingsNote("""
            Appears at game start and after levels 7, 11 and 15, once you are dead or in the fountain: \
            your champion's strong augments per rarity (OP.GG). With Screen Recording allowed, Riftglass \
            takes a single screenshot of the 3 cards (never video) to highlight the best pick directly. \
            \(settings.toggleShortcutLabel) toggles the full list (needs Input Monitoring); holding Tab \
            shows it any time.
            """)
        }
    }
}

private struct SettingsNote: View {
    let text: LocalizedStringKey

    init(_ text: LocalizedStringKey) {
        self.text = text
    }

    var body: some View {
        Text(text).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }
}

struct DiagnosticsSettingsSection: View {
    let model: AppModel
    let settings: AppSettings
    @State private var cacheSize = CacheManager.formattedSize(CacheManager.totalBytes())

    var body: some View {
        Section("Diagnostics & Cache") {
            LabeledContent(
                "League client",
                value: model.isLCUConnected ? String(localized: "Connected") : String(localized: "Not connected")
            )
            LabeledContent(
                "Active region",
                value: settings.effectiveRegion ?? String(localized: "Unknown (open client once)")
            )
            LabeledContent(
                "Data Dragon patch",
                value: model.champSelect.staticData?.version ?? String(localized: "Not loaded yet")
            )
            LabeledContent("Cached data") {
                HStack(spacing: 8) {
                    Text(cacheSize).monospacedDigit().foregroundStyle(.secondary)
                    Button("Clear caches") {
                        model.champSelect.clearAllCaches()
                        cacheSize = CacheManager.formattedSize(CacheManager.totalBytes())
                    }
                }
            }
        }
        .onAppear { cacheSize = CacheManager.formattedSize(CacheManager.totalBytes()) }
    }
}

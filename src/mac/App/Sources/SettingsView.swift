import ServiceManagement
import SwiftUI

/// Riot's required legal notice – shown in onboarding, settings, the panels and the README (PLAN §4.6).
enum Disclaimer {
    static let full = """
    Riftglass isn't endorsed by Riot Games and doesn't reflect the views or opinions of Riot Games or \
    anyone officially involved in producing or managing Riot Games properties. Riot Games, and all \
    associated properties are trademarks or registered trademarks of Riot Games, Inc.
    """

    static let short = "Riftglass isn't endorsed by Riot Games. League of Legends is a trademark of Riot Games, Inc."
}

struct SettingsView: View {
    let model: AppModel
    @Bindable var settings: AppSettings
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        TabView {
            tab("General", systemImage: "gearshape") {
                Section {
                    Toggle("Launch at login", isOn: $launchAtLogin)
                        .onChange(of: launchAtLogin) { _, enabled in setLaunchAtLogin(enabled) }
                    UpdateSettingsRow()
                }
                DiagnosticsSettingsSection(model: model, settings: settings)
            }
            tab("Champ Select", systemImage: "person.2") {
                ChampSelectSettingsSections(model: model, settings: settings)
            }
            tab("In game", systemImage: "gamecontroller") {
                InGameSettingsSections(model: model, settings: settings)
            }
            tab("About Riftglass", systemImage: "info.circle") { AboutSettingsSection() }
        }
        .frame(width: 540, height: 560)
        .onAppear { launchAtLogin = SMAppService.mainApp.status == .enabled }
    }

    private func tab(
        _ title: LocalizedStringKey,
        systemImage: String,
        @ViewBuilder content: () -> some View
    ) -> some View {
        Form(content: content)
            .formStyle(.grouped)
            .tabItem { Label(title, systemImage: systemImage) }
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        guard enabled != (SMAppService.mainApp.status == .enabled) else { return }
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}

struct AboutSettingsSection: View {
    private var version: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "–"
        return "\(short) (\(build))"
    }

    var body: some View {
        Section {
            HStack(spacing: 14) {
                RiftMark().frame(height: 52)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Riftglass").font(.name(24))
                    Text("Version \(version)").foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)
            Text("""
            Only reads local interfaces of the League client (LCU, Live Client Data API). No memory reading, \
            no injection, no input automation, no telemetry. Builds and ranks: OP.GG. Riftglass only changes \
            its own rune pages and item sets.
            """)
            .fixedSize(horizontal: false, vertical: true)
            Text(Disclaimer.full)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

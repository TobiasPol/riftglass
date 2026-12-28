import AppKit
import OverlayKit
import SwiftUI

/// First-launch window: what Riftglass does, the Riot notice, and Input Monitoring for the Tab overlay.
struct OnboardingView: View {
    let settings: AppSettings
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 18) {
                RiftMark().frame(height: 76)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Welcome to Riftglass").font(.name(30))
                    Text("It lives in your menu bar and opens when League does.")
                        .font(.system(size: 13)).foregroundStyle(Palette.secondaryText)
                }
            }
            topic("In champ select") {
                Text("A panel docks next to the client: your matchup, options and a build to import with one click.")
            }
            topic("In game") {
                Text("Hold Tab to see ranks, CS/min and your build progress.")
                InputMonitoringStep()
                ScreenRecordingStep()
            }
            topic("Where the data comes from") {
                Text("""
                Builds, win rates and ranks come from OP.GG (public interface, no account). For ranks, the Riot \
                IDs of the players in your game are sent to OP.GG – you can turn this off in Settings.
                """)
            }
            HStack(alignment: .bottom, spacing: 20) {
                Text(Disclaimer.full).font(.note).foregroundStyle(Palette.tertiaryText)
                Button("Let’s go") {
                    settings.onboardingCompleted = true
                    dismissWindow(id: OnboardingView.windowID)
                }
                .buttonStyle(PrimaryButtonStyle())
                .keyboardShortcut(.defaultAction)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(28)
        .frame(width: 540)
        .background(Palette.ground.opacity(1))
        .foregroundStyle(Palette.text)
        .preferredColorScheme(.dark)
    }

    private func topic(_ title: LocalizedStringKey, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.name(18)).accessibilityAddTraits(.isHeader)
            content()
        }
        .font(.system(size: 13))
    }

    static let windowID = "onboarding"
}

/// Input Monitoring status with request / open-settings / relaunch actions.
struct InputMonitoringStep: View {
    @State private var granted = HotkeyMonitor.hasPermission

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(
                granted ? "Input Monitoring allowed" : "Input Monitoring missing",
                systemImage: granted ? "checkmark" : "exclamationmark.triangle.fill"
            )
            .font(.body.weight(.medium))
            .foregroundStyle(granted ? Color.primary : Color.orange)
            Text("""
            Riftglass only reads whether Tab or ⌥A is pressed (listen-only, no input is changed). Riftglass \
            has to be restarted after allowing it.
            """)
            .fixedSize(horizontal: false, vertical: true)
            HStack {
                if !granted {
                    Button("Request access") { granted = HotkeyMonitor.requestPermission() }
                    Button("Open System Settings") { Self.openPrivacySettings() }
                }
                Button("Restart Riftglass") { Self.relaunch() }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .task(id: granted) {
            while !granted, !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                granted = HotkeyMonitor.hasPermission
            }
        }
    }

    static func openPrivacySettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")
        if let url {
            NSWorkspace.shared.open(url)
        }
    }

    static func relaunch() {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { _, _ in
            Task { @MainActor in NSApplication.shared.terminate(nil) }
        }
    }
}

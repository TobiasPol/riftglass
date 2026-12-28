import LeagueKit
import SwiftUI

@main
struct RiftglassApp: App {
    @NSApplicationDelegateAdaptor(RiftglassAppDelegate.self) private var appDelegate
    @State private var model = AppModel()
    @State private var updater = Updater()

    var body: some Scene {
        MenuBarExtra {
            MenuBarContent(model: model, updater: updater)
        } label: {
            MenuBarLabel(model: model, appDelegate: appDelegate)
        }
        .menuBarExtraStyle(.window)

        Window("Welcome to Riftglass", id: OnboardingView.windowID) {
            OnboardingView(settings: model.settings)
        }
        .windowResizability(.contentSize)

        Settings {
            SettingsView(model: model, settings: model.settings)
                .environment(updater)
        }
    }
}

/// Bridges app launch into `AppModel.start()` without waiting on menu bar view rendering.
@MainActor
final class RiftglassAppDelegate: NSObject, NSApplicationDelegate {
    private var model: AppModel?
    private var didFinishLaunching = false

    func bind(model: AppModel) {
        self.model = model
        if didFinishLaunching, ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil {
            model.start()
        }
    }

    func applicationDidFinishLaunching(_: Notification) {
        didFinishLaunching = true
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        model?.start()
    }
}

/// Menu bar icon; binds the model to the app delegate and opens onboarding on first launch.
private struct MenuBarLabel: View {
    let model: AppModel
    let appDelegate: RiftglassAppDelegate
    @Environment(\.openWindow) private var openWindow
    @State private var didCheckOnboarding = false

    var body: some View {
        Image(nsImage: RiftMarkGeometry.menuBarImage(active: model.mode != .dormant))
            .accessibilityLabel("Riftglass")
            .onAppear {
                appDelegate.bind(model: model)
                guard !didCheckOnboarding,
                      ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil
                else { return }
                didCheckOnboarding = true
                model.start()
                if !model.settings.onboardingCompleted {
                    WindowFront.open(OnboardingView.windowID, using: openWindow)
                }
            }
    }
}

/// Menu bar apps are not frontmost, so `activate()` alone leaves new windows behind other apps
/// (e.g. the League client). Open the window, then order it to the front explicitly.
@MainActor
enum WindowFront {
    static func open(_ id: String, using openWindow: OpenWindowAction) {
        NSApplication.shared.activate()
        openWindow(id: id)
        raise(matching: id)
    }

    /// `SettingsLink` cannot be used here: it opens the window behind everything else in an
    /// accessory (LSUIElement) app and offers no hook to raise it afterwards.
    static func openSettings(using openSettings: OpenSettingsAction) {
        NSApplication.shared.activate()
        openSettings()
        raise(matching: nil)
    }

    private static func raise(matching id: String?) {
        Task { @MainActor in
            // The window is created asynchronously; retry briefly until it exists.
            for _ in 0 ..< 10 {
                try? await Task.sleep(for: .milliseconds(50))
                let window = NSApplication.shared.windows.first { candidate in
                    guard candidate.level == .normal, candidate.canBecomeMain else { return false }
                    if let id {
                        return candidate.identifier?.rawValue.contains(id) == true
                    }
                    return candidate.identifier?.rawValue.contains(OnboardingView.windowID) != true
                }
                guard let window else { continue }
                window.makeKeyAndOrderFront(nil)
                window.orderFrontRegardless()
                return
            }
        }
    }
}

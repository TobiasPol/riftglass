import AppKit
import OverlayKit
import SwiftUI

/// Optional Screen Recording permission for live ARAM: Mayhem augment card highlighting.
struct ScreenRecordingStep: View {
    @State private var granted = ScreenCapture.hasPermission

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(
                granted ? "Screen Recording allowed" : "Screen Recording missing (optional)",
                systemImage: granted ? "checkmark" : "eye.slash"
            )
            .font(.body.weight(.medium))
            .foregroundStyle(granted ? Color.primary : Color.secondary)
            Text("""
            Used only for a single screenshot of the 3 ARAM: Mayhem augment cards to highlight the strongest \
            pick directly on screen. Never records video.
            """)
            .fixedSize(horizontal: false, vertical: true)
            if !granted {
                HStack {
                    Button("Request access") { granted = ScreenCapture.requestPermission() }
                    Button("Open System Settings") { Self.openScreenRecordingSettings() }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .task(id: granted) {
            while !granted, !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                granted = ScreenCapture.hasPermission
            }
        }
    }

    static func openScreenRecordingSettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")
        if let url {
            NSWorkspace.shared.open(url)
        }
    }
}

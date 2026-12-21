import LeagueKit
import SwiftUI

/// Running respawn countdowns in the Tab overlay.
struct ObjectivesBar: View {
    let timers: [ObjectiveTimer]
    let gameTime: Double

    var body: some View {
        HStack(spacing: 8) {
            Text("Objectives").font(.system(size: 10)).foregroundStyle(Palette.secondaryText)
            ForEach(timers) { timer in
                HStack(spacing: 4) {
                    Circle().fill(color(for: timer.kind)).frame(width: 6, height: 6)
                    Text(name(of: timer)).font(.system(size: 10))
                    Text(timer.formattedRemaining(at: gameTime))
                        .font(.system(size: 10, weight: .semibold).monospacedDigit())
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
            }
            Spacer(minLength: 0)
        }
    }

    private func name(of timer: ObjectiveTimer) -> String {
        switch timer.kind {
        case .dragon: String(localized: "Dragon")
        case .elder: String(localized: "Elder")
        case .baron: String(localized: "Baron")
        case .inhibitor: timer.inhibitor.map(name(of:)) ?? String(localized: "Inhibitor")
        }
    }

    /// Whole phrases, because the word order differs between languages.
    private func name(of inhibitor: Inhibitor) -> String {
        switch (inhibitor.team, inhibitor.lane) {
        case (.blue, .top): String(localized: "Blue Top Inhib")
        case (.blue, .mid): String(localized: "Blue Mid Inhib")
        case (.blue, .bot): String(localized: "Blue Bot Inhib")
        case (.red, .top): String(localized: "Red Top Inhib")
        case (.red, .mid): String(localized: "Red Mid Inhib")
        case (.red, .bot): String(localized: "Red Bot Inhib")
        }
    }

    private func color(for kind: ObjectiveTimer.Kind) -> Color {
        switch kind {
        case .dragon: Palette.accent
        case .elder: Palette.negative
        case .baron: Color(red: 0.86, green: 0.62, blue: 0.98)
        case .inhibitor: Palette.positive
        }
    }
}

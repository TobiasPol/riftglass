import LeagueKit
import SwiftUI

/// Running respawn countdowns in the Tab overlay.
struct ObjectivesBar: View {
    let timers: [ObjectiveTimer]
    let gameTime: Double

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 18) {
            Text("Objectives").font(.label).foregroundStyle(Palette.secondaryText)
            ForEach(timers) { timer in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(name(of: timer)).font(.label)
                    Text(timer.formattedRemaining(at: gameTime)).font(.figure(16)).foregroundStyle(Palette.facet)
                }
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
}

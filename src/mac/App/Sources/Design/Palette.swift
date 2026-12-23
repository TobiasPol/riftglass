import SwiftUI

/// Colours sampled from the app icon: a cut shard in deep water. Every colour has one meaning –
/// `favour` and `against` are the two sides of a matchup, never decoration. Cyan against red instead of
/// green against red also keeps them apart for red-green colour-blind players.
enum Palette {
    /// The sheet everything lies on. Slightly translucent, because the panels float over the client and game.
    static let ground = Color(red: 0.055, green: 0.141, blue: 0.200).opacity(0.97)
    /// One plane up: what can be acted on (the build, the own row, buttons).
    static let raised = Color(red: 0.094, green: 0.208, blue: 0.275)
    static let line = Color(red: 0.180, green: 0.310, blue: 0.384)

    static let text = Color(red: 0.918, green: 0.965, blue: 0.973)
    static let secondaryText = Color(red: 0.667, green: 0.765, blue: 0.804)
    /// Notes and captions; 5:1 on `ground`.
    static let tertiaryText = Color(red: 0.525, green: 0.639, blue: 0.686)

    /// The shard's lightest facet: the main action and the current selection.
    static let facet = Color(red: 0.851, green: 0.969, blue: 0.984)
    /// Text on `facet`.
    static let onFacet = Color(red: 0.043, green: 0.114, blue: 0.165)

    static let favour = Color(red: 0.478, green: 0.827, blue: 0.890)
    static let against = Color(red: 0.941, green: 0.471, blue: 0.541)

    /// Damage types, as League colours them.
    static let physical = Color(red: 0.910, green: 0.635, blue: 0.353)
    static let magic = Color(red: 0.655, green: 0.608, blue: 0.949)

    /// Colour of a win rate: only clear differences take a side.
    static func winRate(_ value: Double, margin: Double = 0.015) -> Color {
        if value >= 0.5 + margin {
            return favour
        }
        return value <= 0.5 - margin ? against : text
    }
}

extension Font {
    /// Names and section titles: Avenir Next Condensed ships with macOS and reads like a scoreboard.
    static func name(_ size: CGFloat) -> Font {
        .custom("AvenirNextCondensed-DemiBold", fixedSize: size)
    }

    /// Numbers to compare; digits share one width, so columns line up.
    static func figure(_ size: CGFloat) -> Font {
        .custom("AvenirNextCondensed-DemiBold", fixedSize: size).monospacedDigit()
    }

    /// Sentences and labels.
    static let reading = Font.system(size: 12)
    static let label = Font.system(size: 11)
    /// The smallest size in the app.
    static let note = Font.system(size: 10)
}

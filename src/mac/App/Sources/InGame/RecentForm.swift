import Foundation

/// Averages over the recorded games, for the menu bar. The player's own data only.
struct RecentForm: Equatable {
    /// Fewer games say nothing about form.
    static let minimumGames = 3

    let games: Int
    /// `(K + A) / D` over all games together, so one deathless game does not dominate.
    let kda: Double
    let csPerMinute: Double?
    let killParticipation: Double?

    init?(games: [GameSummary]) {
        guard games.count >= Self.minimumGames else { return nil }
        self.games = games.count
        let takedowns = games.reduce(0) { $0 + $1.kills + $1.assists }
        kda = Double(takedowns) / Double(max(games.reduce(0) { $0 + $1.deaths }, 1))
        csPerMinute = Self.average(games.compactMap(\.csPerMinute))
        killParticipation = Self.average(games.compactMap(\.killParticipation))
    }

    private static func average(_ values: [Double]) -> Double? {
        values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }
}

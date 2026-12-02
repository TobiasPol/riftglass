import Foundation

/// Rough shape of a team from Data Dragon's ratings and tags – an estimate for champ select, not a
/// statistic. Only champions the player can see go in.
public struct TeamProfile: Equatable, Sendable {
    public let count: Int
    /// Estimated share of physical damage (0…1); nil when no champion has ratings.
    public let physicalShare: Double?
    /// Tanks, and fighters with high defense.
    public let frontline: Int
    /// Champions whose primary class is assassin.
    public let assassins: Int

    public let isEmpty: Bool

    public init(champions: [Champion]) {
        count = champions.count
        isEmpty = champions.isEmpty
        var weighted = 0.0
        var weights = 0.0
        for champion in champions {
            guard let share = Self.physicalShare(of: champion) else { continue }
            // Tanks and supports deal less of a team's damage.
            let weight = ["Tank", "Support"].contains(champion.tags?.first) ? 0.5 : 1
            weighted += weight * share
            weights += weight
        }
        physicalShare = weights > 0 ? weighted / weights : nil
        frontline = champions.count(where: Self.isFrontline)
        assassins = champions.count { $0.tags?.first == "Assassin" }
    }

    /// Physical share of one champion's damage from Data Dragon's ratings; nil without ratings.
    public static func physicalShare(of champion: Champion) -> Double? {
        guard let info = champion.info, info.attack + info.magic > 0 else { return nil }
        return Double(info.attack) / Double(info.attack + info.magic)
    }

    public static func isFrontline(_ champion: Champion) -> Bool {
        let tags = champion.tags ?? []
        return tags.contains("Tank") || (tags.first == "Fighter" && (champion.info?.defense ?? 0) >= 5)
    }
}

/// Neutral observations about both teams; the UI words them as options, never as instructions.
public enum CompHint: Equatable, Sendable {
    case enemyMostlyPhysical(Double)
    case enemyMostlyMagic(Double)
    case manyEnemyAssassins(Int)
    case noAllyFrontline
    /// The own team leans on one damage type – easy to itemize against.
    case allyMostlyPhysical(Double)
    case allyMostlyMagic(Double)
    /// Several tanks or durable fighters on the enemy side.
    case manyEnemyFrontliners(Int)

    /// At most three hints, most relevant first. Damage needs three visible champions to mean anything.
    public static func hints(ally: TeamProfile, enemy: TeamProfile) -> [CompHint] {
        var hints: [CompHint] = []
        if enemy.count >= 3, let share = enemy.physicalShare {
            if share >= 0.7 {
                hints.append(.enemyMostlyPhysical(share))
            } else if share <= 0.3 {
                hints.append(.enemyMostlyMagic(1 - share))
            }
        }
        if enemy.assassins >= 2 {
            hints.append(.manyEnemyAssassins(enemy.assassins))
        }
        if ally.count >= 4, ally.frontline == 0 {
            hints.append(.noAllyFrontline)
        }
        if ally.count >= 3, let share = ally.physicalShare {
            if share >= 0.75 {
                hints.append(.allyMostlyPhysical(share))
            } else if share <= 0.25 {
                hints.append(.allyMostlyMagic(1 - share))
            }
        }
        if enemy.frontline >= 3 {
            hints.append(.manyEnemyFrontliners(enemy.frontline))
        }
        return Array(hints.prefix(3))
    }
}

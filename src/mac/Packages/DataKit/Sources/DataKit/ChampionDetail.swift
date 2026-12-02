import Foundation

/// Riot's per-champion Data Dragon file (`champion/<Key>.json`): the tips for playing the champion
/// and against it, and the ability names. Localized with the Data Dragon locale.
public struct ChampionDetail: Decodable, Equatable, Sendable {
    public struct Ability: Decodable, Equatable, Sendable {
        public let id: String
        public let name: String

        public init(id: String, name: String) {
            self.id = id
            self.name = name
        }
    }

    public struct Passive: Decodable, Equatable, Sendable {
        public let name: String
    }

    /// Data Dragon key, e.g. `MonkeyKing`.
    public let id: String
    public let name: String
    /// Tips for playing the champion; some newer champions have none.
    public let allyTips: [String]
    /// Tips for playing against the champion.
    public let enemyTips: [String]
    /// Q, W, E, R in this order.
    public let spells: [Ability]
    public let passive: Passive?

    enum CodingKeys: String, CodingKey {
        case id, name, spells, passive
        case allyTips = "allytips"
        case enemyTips = "enemytips"
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        allyTips = try Self.cleaned(container.decodeIfPresent([String].self, forKey: .allyTips))
        enemyTips = try Self.cleaned(container.decodeIfPresent([String].self, forKey: .enemyTips))
        spells = try container.decodeIfPresent([Ability].self, forKey: .spells) ?? []
        passive = try container.decodeIfPresent(Passive.self, forKey: .passive)
    }

    public init(
        id: String,
        name: String,
        allyTips: [String] = [],
        enemyTips: [String] = [],
        spells: [Ability] = [],
        passive: Passive? = nil
    ) {
        self.id = id
        self.name = name
        self.allyTips = allyTips
        self.enemyTips = enemyTips
        self.spells = spells
        self.passive = passive
    }

    /// Name of the ability on a key (`Q`, `W`, `E`, `R`); nil for other keys or missing data.
    public func abilityName(_ key: String) -> String? {
        guard let index = ["Q", "W", "E", "R"].firstIndex(of: key.uppercased()), index < spells.count else {
            return nil
        }
        return spells[index].name
    }

    /// Riot's tips sometimes carry markup (`<br>`) or are empty strings.
    private static func cleaned(_ tips: [String]?) -> [String] {
        (tips ?? []).map {
            $0.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
                .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        .filter { !$0.isEmpty }
    }
}

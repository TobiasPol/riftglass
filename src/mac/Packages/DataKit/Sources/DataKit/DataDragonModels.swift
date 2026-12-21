import Foundation

/// Abstraction over HTTP GET so Data Dragon can be tested offline.
public protocol HTTPFetching: Sendable {
    func data(from url: URL) async throws -> Data
}

public struct URLSessionFetcher: HTTPFetching {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func data(from url: URL) async throws -> Data {
        // Shorter than the 60 s default: champ select waits for this, and a cached patch is the fallback.
        let (data, response) = try await session.data(for: URLRequest(url: url, timeoutInterval: 15))
        guard let http = response as? HTTPURLResponse, (200 ..< 300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return data
    }
}

public struct DDImage: Decodable, Equatable, Sendable {
    public let full: String
}

public struct Champion: Decodable, Equatable, Sendable {
    /// Riot's rough 0–10 ratings, e.g. Ahri: attack 3, magic 8.
    public struct Info: Decodable, Equatable, Sendable {
        public let attack: Int
        public let defense: Int
        public let magic: Int
        public let difficulty: Int
    }

    /// Alias used in asset paths, e.g. "MonkeyKing".
    public let id: String
    /// Numeric champion ID as used by the LCU, e.g. "62".
    public let key: String
    public let name: String
    public let image: DDImage
    public let info: Info?
    /// Class tags, primary first, e.g. ["Fighter", "Tank"].
    public let tags: [String]?
}

public struct SummonerSpell: Decodable, Equatable, Sendable {
    public let id: String
    public let key: String
    public let name: String
    public let image: DDImage
}

public struct RuneStyle: Decodable, Equatable, Sendable {
    public struct Slot: Decodable, Equatable, Sendable {
        public let runes: [Rune]
    }

    public struct Rune: Decodable, Equatable, Sendable {
        public let id: Int
        public let key: String
        public let icon: String
        public let name: String
    }

    public let id: Int
    public let key: String
    public let icon: String
    public let name: String
    public let slots: [Slot]
}

public struct Item: Decodable, Equatable, Sendable {
    public struct Gold: Decodable, Equatable, Sendable {
        public let total: Int
        public let purchasable: Bool?
    }

    public let name: String
    public let image: DDImage
    public let gold: Gold?
    public let from: [String]?
    /// Riot's shop categories, e.g. ["Health", "SpellDamage"]; the same in every language.
    public let tags: [String]?
    /// Item this one develops from without being bought (Muramana from Manamune).
    public let specialRecipe: Int?
}

/// `{ "data": { key: value } }` wrapper used by champion/summoner/item JSONs.
struct DataContainer<Value: Decodable & Sendable>: Decodable, Sendable {
    let data: [String: Value]
}

/// All static data of one patch, indexed the way the LCU refers to things.
public struct StaticData: Equatable, Sendable {
    public let version: String
    public let championsById: [Int: Champion]
    public let spellsById: [Int: SummonerSpell]
    public let runesById: [Int: RuneStyle.Rune]
    public let runeStylesById: [Int: RuneStyle]
    public let itemsById: [Int: Item]
    /// Total item prices for the gold estimate.
    public let itemPrices: [Int: Int]
    /// Item ID → direct component item IDs (e.g. for subtracting owned components from item cost). An item
    /// that develops from another one (Muramana, Runic Compass) has that one as its component.
    public let itemRecipes: [Int: [Int]]
    /// Item that cannot be bought → the item to buy for it.
    public let itemEvolutions: [Int: Int]

    init(
        version: String,
        championsById: [Int: Champion],
        spellsById: [Int: SummonerSpell],
        runesById: [Int: RuneStyle.Rune],
        runeStylesById: [Int: RuneStyle],
        itemsById: [Int: Item]
    ) {
        self.version = version
        self.championsById = championsById
        self.spellsById = spellsById
        self.runesById = runesById
        self.runeStylesById = runeStylesById
        self.itemsById = itemsById
        itemPrices = itemsById.compactMapValues { $0.gold?.total }
        let evolutions = itemsById.compactMapValues { item in
            item.gold?.purchasable == false ? item.specialRecipe.flatMap { $0 > 0 ? $0 : nil } : nil
        }
        itemEvolutions = evolutions.mapValues { origin in
            // Runic Compass → World Atlas over several steps; bounded in case the data has a loop.
            (0 ..< 5).reduce(origin) { item, _ in evolutions[item] ?? item }
        }
        itemRecipes = itemsById.reduce(into: [:]) { recipes, entry in
            let components = (entry.value.from?.compactMap(Int.init) ?? []) + [evolutions[entry.key]].compactMap(\.self)
            if !components.isEmpty {
                recipes[entry.key] = components
            }
        }
    }

    public func champion(_ id: Int) -> Champion? {
        championsById[id]
    }

    /// Data Dragon key (e.g. "MonkeyKing") → champion (case-insensitive for e.g. `FiddleSticks`).
    public func champion(key: String) -> Champion? {
        championsById.values.first { $0.id.caseInsensitiveCompare(key) == .orderedSame }
    }
}

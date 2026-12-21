/// The ARAM bench. No recorded session has a filled one (docs/SPIKE.md), so it is read leniently:
/// `[{"championId": 1, …}]` or plain IDs; anything else means "no bench", never a lost session.
struct ChampSelectBench: Decodable, Equatable, Sendable {
    let championIds: [Int]

    init(from decoder: Decoder) {
        let entries = (try? decoder.singleValueContainer().decode([BenchEntry].self)) ?? []
        championIds = entries.compactMap(\.championId).filter { $0 > 0 }
    }
}

private struct BenchEntry: Decodable {
    let championId: Int?

    private enum CodingKeys: CodingKey {
        case championId
    }

    init(from decoder: Decoder) {
        championId = (try? decoder.singleValueContainer().decode(Int.self))
            ?? (try? decoder.container(keyedBy: CodingKeys.self).decode(Int.self, forKey: .championId))
    }
}

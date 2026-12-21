import Foundation

/// OP.GG's tier list for all lanes from `lol_list_lane_meta_champions` – one request (~14 KB) for
/// every champion, used to guess enemy lanes (`LaneAssigner`) and for pick and ban options.
public struct OPGGLaneMetaProvider: Sendable {
    static let fields = Role.allCases.map {
        "data.positions.\($0.opggPosition)[].{champion,role_rate,tier,win_rate,pick_rate,ban_rate,play,is_rip}"
    }

    private let client: OPGGClient
    private let cache: ResponseCache

    public init(client: OPGGClient = OPGGClient(), cache: ResponseCache = ResponseCache(name: "opgg-lane-meta")) {
        self.client = client
        self.cache = cache
    }

    public func laneMeta() async throws -> LaneMeta {
        // v2: the full tier list; older cached answers only have lane shares.
        try await cache.load("lane-meta-v2") { text in
            // Without lanes it is not an answer – this one feeds every lane guess for hours.
            let meta = try LaneMeta.parse(OPGGNotation.parse(text))
            guard !meta.isEmpty else { throw OPGGError.emptyResponse }
            return meta
        } fetch: { [client] in
            try await client.callTool("lol_list_lane_meta_champions", arguments: [
                "position": .string("all"),
                "desired_output_fields": .strings(Self.fields)
            ])
        }
    }

    public func roleRates() async throws -> RoleRates {
        try await laneMeta().roleRates
    }

    static func roleRates(from value: NotationValue) -> RoleRates {
        LaneMeta.parse(value).roleRates
    }
}

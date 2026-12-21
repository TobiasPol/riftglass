import LeagueKit
import StatsKit
import SwiftUI

/// Both teams of the Tab overlay, split by the fracture.
struct TeamsTable: View {
    let snapshot: LiveGameSnapshot
    let coordinator: InGameCoordinator

    var body: some View {
        let blue = players("ORDER"), red = players("CHAOS")
        HStack(alignment: .top, spacing: 0) {
            // Practice tool / custom games may have an empty team.
            if !blue.isEmpty {
                TeamColumn(title: "Blue", players: blue, me: snapshot.me, coordinator: coordinator)
            }
            if !blue.isEmpty, !red.isEmpty {
                Fracture(position: 0.5, reach: 8)
                    .stroke(Palette.line, style: StrokeStyle(lineWidth: 1.5, lineJoin: .miter))
                    .frame(width: 24)
            }
            if !red.isEmpty {
                TeamColumn(title: "Red", players: red, me: snapshot.me, coordinator: coordinator)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func players(_ team: String) -> [LivePlayer] {
        snapshot.players.filter { $0.team == team }
    }
}

private struct TeamColumn: View {
    let title: LocalizedStringKey
    let players: [LivePlayer]
    let me: LivePlayer?
    let coordinator: InGameCoordinator

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(title).font(.name(16))
                Spacer(minLength: 0)
                Text("KDA").frame(width: PlayerRow.kdaWidth, alignment: .trailing)
                Text("CS").frame(width: PlayerRow.csWidth, alignment: .trailing)
            }
            .font(.note)
            .foregroundStyle(Palette.secondaryText)
            .padding(.horizontal, 6)
            ForEach(Array(players.enumerated()), id: \.offset) { _, player in
                PlayerRow(
                    player: player,
                    isMe: player == me,
                    rank: coordinator.ranks[player.displayID],
                    coordinator: coordinator
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct PlayerRow: View {
    static let kdaWidth: CGFloat = 58
    static let csWidth: CGFloat = 34

    let player: LivePlayer
    let isMe: Bool
    let rank: PlayerRank?
    let coordinator: InGameCoordinator

    private var subtitle: String {
        if let rank {
            if rank.isRanked, let winRate = rank.winRate, let games = rank.games {
                return String(localized: "\(rank.label), \(percent(winRate)) (\(games))")
            }
            return rank.label
        }
        if player.isBot == true || !coordinator.settings.ranksEnabled || coordinator.settings.effectiveRegion == nil {
            return player.championName
        }
        return "…"
    }

    var body: some View {
        HStack(spacing: 0) {
            ChampionIcon(key: player.championKey, champSelect: coordinator.champSelect, size: 30)
                .padding(.trailing, 8)
            VStack(alignment: .leading, spacing: 0) {
                Text(player.riotIDParts?.gameName ?? player.championName).font(.name(15)).lineLimit(1)
                Text(subtitle)
                    .font(.note).foregroundStyle(Palette.secondaryText)
                    .lineLimit(1).minimumScaleFactor(0.9)
            }
            Spacer(minLength: 4)
            Text("\(player.scores.kills)/\(player.scores.deaths)/\(player.scores.assists)")
                .font(.figure(15))
                .frame(width: Self.kdaWidth, alignment: .trailing)
            Text("\(player.scores.creepScore)")
                .font(.figure(15))
                .foregroundStyle(Palette.secondaryText)
                .frame(width: Self.csWidth, alignment: .trailing)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(isMe ? Palette.raised : .clear, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
    }
}

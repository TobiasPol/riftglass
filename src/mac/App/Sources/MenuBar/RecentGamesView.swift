import DataKit
import SwiftUI

/// The last game over its champion's artwork.
struct LastGameView: View {
    let game: GameSummary
    let champSelect: ChampSelectCoordinator

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: -1) {
                    if let won = game.won {
                        Text(won ? "Win" : "Loss").font(.name(15))
                            .foregroundStyle(won ? Palette.favour : Palette.against)
                    }
                    Text(game.championName).font(.name(24)).lineLimit(1)
                    Text("Last game, \(game.minutes) min").font(.label).foregroundStyle(Palette.secondaryText)
                }
                Spacer(minLength: 8)
                Text(game.kdaText).font(.figure(24))
            }
            .padding(.horizontal, SheetMetrics.margin)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity, minHeight: 104, alignment: .bottom)
            .background(artwork)
            figures.padding(.horizontal, SheetMetrics.margin)
        }
    }

    @ViewBuilder
    private var artwork: some View {
        if let id = champSelect.championId(for: game) {
            GeometryReader { proxy in
                ChampionArt(championId: id, champSelect: champSelect)
                    .frame(width: proxy.size.width, height: max(proxy.size.width, 104))
                    .offset(y: -40)
                    .frame(width: proxy.size.width, height: 104, alignment: .top)
                    .overlay {
                        LinearGradient(
                            colors: [Palette.onFacet.opacity(0.1), Palette.onFacet.opacity(0.9)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }
                    .clipped()
            }
        } else {
            Palette.raised
        }
    }

    private var figures: some View {
        HStack(alignment: .top, spacing: 18) {
            if let cs = game.csPerMinute {
                Figure(value: cs.formatted(.number.precision(.fractionLength(1))), caption: "CS/min")
            }
            if let participation = game.killParticipation {
                Figure(value: percent(participation), caption: "Kills involved")
            }
            if let damage = game.damageShare {
                Figure(value: percent(damage), caption: "Damage")
            }
            if let vision = game.visionScore {
                Figure(value: "\(vision)", caption: "Vision")
            }
            if game.buildTotal > 0 {
                Figure(value: "\(game.buildDone)/\(game.buildTotal)", caption: "Build")
            }
        }
    }
}

/// The games before it, with the averages over all of them.
struct RecentGamesView: View {
    let games: [GameSummary]
    let champSelect: ChampSelectCoordinator

    var body: some View {
        let wins = games.filter { $0.won == true }.count
        let losses = games.filter { $0.won == false }.count
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text("Recent games").font(.name(16))
                Spacer()
                if wins + losses > 0 {
                    Text("\(wins)W – \(losses)L").font(.figure(14)).foregroundStyle(Palette.secondaryText)
                }
            }
            if let form = RecentForm(games: games) {
                HStack(spacing: 10) {
                    Text("Ø KDA \(form.kda.formatted(.number.precision(.fractionLength(1))))")
                    if let cs = form.csPerMinute {
                        Text("Ø \(cs.formatted(.number.precision(.fractionLength(1)))) CS/min")
                    }
                    if let participation = form.killParticipation {
                        Text("Ø KP \(percent(participation))")
                    }
                }
                .font(.label.monospacedDigit())
                .foregroundStyle(Palette.secondaryText)
                .help("Average of your last \(form.games) games")
            }
            ForEach(games.dropFirst().prefix(4), content: row)
        }
    }

    private func row(_ game: GameSummary) -> some View {
        HStack(spacing: 8) {
            ChampionIcon(key: key(of: game), champSelect: champSelect, size: 22)
            Text(game.championName).font(.name(14)).lineLimit(1)
            Spacer(minLength: 4)
            Text(game.kdaText).font(.figure(14))
            Text("\(game.minutes)m").font(.figure(14)).foregroundStyle(Palette.secondaryText)
                .lineLimit(1).frame(width: 44, alignment: .trailing)
            Group {
                if let won = game.won {
                    Text(won ? "W" : "L").foregroundStyle(won ? Palette.favour : Palette.against)
                }
            }
            .font(.figure(14))
            .frame(width: 14, alignment: .trailing)
        }
    }

    private func key(of game: GameSummary) -> String {
        game.championKey ?? champSelect.championId(for: game).map(champSelect.key(of:)) ?? ""
    }
}

extension ChampSelectCoordinator {
    /// Resolves a summary's champion across languages: stored ID first, then Data Dragon key, then name.
    func championId(for game: GameSummary) -> Int? {
        if let id = game.championId {
            return id
        }
        if let key = game.championKey, let champ = staticData?.champion(key: key), let id = Int(champ.key) {
            return id
        }
        return staticData?.championsById.first { $0.value.name == game.championName }?.key
    }
}

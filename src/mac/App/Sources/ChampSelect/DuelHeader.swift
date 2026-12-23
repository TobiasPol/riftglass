import DataKit
import LeagueKit
import StatsKit
import SwiftUI

/// Top of the champ-select panel: the own champion and, once known, the lane opponent – split by the
/// fracture, which gives the side with the better head-to-head win rate more room.
struct DuelHeader: View {
    let coordinator: ChampSelectCoordinator
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let height: CGFloat = 116

    private var opponent: LaneAssigner.Assignment? {
        coordinator.briefing.opponent
    }

    private var winRate: Double? {
        coordinator.briefing.matchup?.winRate
    }

    var body: some View {
        if let championId = coordinator.championId {
            duel(championId)
        } else {
            waiting
        }
    }

    private var queueName: String {
        coordinator.queue?.displayName ?? coordinator.mode.displayName
    }

    private var waiting: some View {
        HStack(spacing: 10) {
            RiftMark().frame(height: 30)
            VStack(alignment: .leading, spacing: 0) {
                Text("Champ Select").font(.name(20))
                Text(queueName).font(.label).foregroundStyle(Palette.secondaryText)
            }
        }
        .padding(.horizontal, SheetMetrics.margin)
        .padding(.top, 14)
    }

    private func duel(_ championId: Int) -> some View {
        let position = Fracture.position(winRate: winRate)
        return GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                let own = opponent == nil ? proxy.size.width : proxy.size.width * position + 20
                art(championId, width: own)
                if let opponent {
                    art(opponent.championId, width: proxy.size.width - own + 40)
                        .frame(width: proxy.size.width, alignment: .trailing)
                        .clipShape(Fracture(position: position, part: .trailing))
                }
                shade
                if opponent != nil {
                    Fracture(position: position)
                        .stroke(Palette.facet, style: StrokeStyle(lineWidth: 2, lineJoin: .miter))
                }
            }
        }
        .frame(height: Self.height)
        .clipped()
        .overlay(alignment: .bottom) { names(championId) }
        .animation(reduceMotion ? nil : .spring(duration: 0.6, bounce: 0.25), value: position)
    }

    /// The art's upper part, where the faces are.
    private func art(_ id: Int, width: CGFloat) -> some View {
        ChampionArt(championId: id, champSelect: coordinator)
            .frame(width: width, height: max(width, Self.height))
            .offset(y: -max(0, width - Self.height) * 0.3)
            .frame(width: width, height: Self.height, alignment: .top)
            .clipped()
    }

    /// Keeps the names readable on any artwork.
    private var shade: some View {
        LinearGradient(
            stops: [
                .init(color: Palette.onFacet.opacity(0.05), location: 0.1),
                .init(color: Palette.onFacet.opacity(0.6), location: 0.5),
                .init(color: Palette.onFacet.opacity(0.9), location: 1)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private func names(_: Int) -> some View {
        HStack(alignment: .bottom, spacing: 12) {
            side(
                name: coordinator.championName ?? "",
                rate: winRate,
                color: winRate.map { Palette.winRate($0) },
                note: queueName,
                alignment: .leading
            )
            Spacer(minLength: 0)
            if let opponent {
                side(
                    name: coordinator.name(of: opponent.championId),
                    rate: winRate.map { 1 - $0 },
                    // From the player's side, like everywhere else: a strong opponent is `against`.
                    color: winRate.map { Palette.winRate($0) },
                    note: opponent
                        .isRevealed ? String(localized: "Lane opponent") : String(localized: "Likely opponent"),
                    alignment: .trailing
                )
            }
        }
        .padding(.horizontal, SheetMetrics.margin)
        .padding(.bottom, 8)
    }

    private func side(
        name: String,
        rate: Double?,
        color: Color?,
        note: String,
        alignment: HorizontalAlignment
    ) -> some View {
        VStack(alignment: alignment, spacing: -1) {
            if let rate {
                Text(percent(rate)).font(.figure(17)).foregroundStyle(color ?? Palette.text)
            }
            Text(name).font(.name(24)).lineLimit(1).minimumScaleFactor(0.7)
            Text(note).font(.label).foregroundStyle(Palette.secondaryText).lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Riot's artwork of a champion; a plain plane until it is loaded or when there is none.
struct ChampionArt: View {
    let championId: Int
    let champSelect: ChampSelectCoordinator
    @State private var loaded: (id: Int, image: NSImage)?

    private var url: URL? {
        champSelect.staticData?.champion(championId).map { champSelect.dataDragon.championArtURL($0) }
    }

    var body: some View {
        let image = url.flatMap { champSelect.icons.cachedImage(for: $0) }
            ?? (loaded?.id == championId ? loaded?.image : nil)
        ZStack {
            Palette.raised
            if let image {
                Image(nsImage: image).resizable().interpolation(.high).scaledToFill()
            }
        }
        .task(id: url) {
            if let url, let image = await champSelect.icons.image(for: url) {
                loaded = (championId, image)
            }
        }
        .accessibilityHidden(true)
    }
}

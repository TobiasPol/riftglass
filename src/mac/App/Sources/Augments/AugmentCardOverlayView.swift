import DataKit
import SwiftUI

/// Direct header bar placed above the 3 ARAM: Mayhem selection cards when live OCR matches them.
/// The best card lies on the bright `favour` plane with a lit top edge; the others stay on the quiet sheet,
/// so the pick reads at a glance. Solid fills only, no `Material` blur in game (GPU cost).
struct AugmentCardOverlayView: View {
    let offer: RecognizedAugmentOffer
    let cardBandWidth: CGFloat
    let icons: IconCache
    var shortcutLabel: String = "⌥A"

    private var slotWidth: CGFloat {
        max(160, (cardBandWidth - 24) / 3)
    }

    var body: some View {
        // The panel is anchored by its bottom edge, so the chips sit right above the cards and the
        // captions grow away from them.
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                if offer.suggestReroll {
                    RerollHint()
                }
                Text("OP.GG tier · \(shortcutLabel) full list")
                    .font(.note)
                    .foregroundStyle(Palette.secondaryText)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Palette.ground, in: Capsule())
            }
            HStack(alignment: .bottom, spacing: 12) {
                ForEach(0 ..< 3, id: \.self) { index in
                    slotView(offer.slots.indices.contains(index) ? offer.slots[index] : nil)
                        .frame(width: slotWidth)
                }
            }
        }
        .padding(.top, 6) // room for the lit edge's glow
        .padding(.bottom, 6)
        .environment(\.colorScheme, .dark)
    }

    @ViewBuilder
    private func slotView(_ slot: RecognizedAugmentSlot?) -> some View {
        if let slot {
            AugmentCardHeader(slot: slot)
        } else {
            // Unrecognized card: nothing, so no guess sits on top of it.
            Color.clear.frame(height: 1)
        }
    }
}

/// One chip above one card: tier, name, build fit and how often the player took it.
private struct AugmentCardHeader: View {
    let slot: RecognizedAugmentSlot

    /// Tier 3 to 5 step back; S to 2 and the best pick stay fully legible.
    private var isQuiet: Bool {
        !slot.isBest && slot.entry.stat.tier > 2
    }

    var body: some View {
        HStack(spacing: 8) {
            badge
            VStack(alignment: .leading, spacing: 0) {
                if slot.isBest {
                    Text("BEST PICK")
                        .font(.name(11))
                        .tracking(0.8)
                        .foregroundStyle(Palette.onFacet.opacity(0.75))
                }
                Text(slot.entry.name)
                    .font(.name(15))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .foregroundStyle(slot.isBest ? Palette.onFacet : Palette.text)
            }
            Spacer(minLength: 0)
            markers
        }
        .padding(.horizontal, 10)
        .frame(height: 40)
        .background(plane)
        .overlay(alignment: .top) {
            if slot.isBest {
                litEdge
            }
        }
        .opacity(isQuiet ? 0.72 : 1)
        .accessibilityElement(children: .combine)
    }

    /// On the bright plane the shared `TierBadge` would vanish (tier 1 is `favour` too), so the best
    /// card inverts it.
    @ViewBuilder
    private var badge: some View {
        if slot.isBest {
            Text(slot.entry.stat.tierLabel)
                .font(.figure(15))
                .frame(width: 24, height: 24)
                .background(Palette.onFacet, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                .foregroundStyle(Palette.facet)
                .help(String(localized: "OP.GG tier"))
        } else {
            TierBadge(stat: slot.entry.stat)
        }
    }

    @ViewBuilder
    private var markers: some View {
        if slot.entry.fit != .none {
            Text(verbatim: "◆")
                .font(.label)
                .foregroundStyle(slot.isBest ? Palette.onFacet : Palette.favour)
                .accessibilityLabel(Text("Goes with your build"))
        }
        if slot.entry.timesPicked > 0 {
            Text(verbatim: "\(slot.entry.timesPicked)×")
                .font(.figure(13))
                .foregroundStyle(slot.isBest ? Palette.onFacet : Palette.facet)
                .padding(.horizontal, 5)
                .frame(height: 18)
                .overlay(
                    Capsule().strokeBorder(slot.isBest ? Palette.onFacet.opacity(0.35) : Palette.line)
                )
                .accessibilityLabel(Text("Taken in \(slot.entry.timesPicked) recent games"))
        }
    }

    private var plane: some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        return shape
            .fill(slot.isBest ? Palette.favour : Palette.ground)
            .overlay(
                shape.strokeBorder(slot.isBest ? Palette.facet : Palette.line, lineWidth: slot.isBest ? 1.5 : 1)
            )
    }

    /// The shard's lightest facet catching light along the top of the best chip.
    private var litEdge: some View {
        Capsule()
            .fill(Palette.facet)
            .frame(height: 3)
            .padding(.horizontal, 12)
            .shadow(color: Palette.facet.opacity(0.7), radius: 5)
            .offset(y: -1.5)
            .accessibilityHidden(true)
    }
}

/// A calm hint when all three offers are weak: neutral colours, since `against` belongs to matchups.
private struct RerollHint: View {
    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "arrow.triangle.2.circlepath")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Palette.secondaryText)
                .accessibilityHidden(true)
            Text("Weak offer – reroll recommended")
                .font(.label.weight(.medium))
                .foregroundStyle(Palette.text)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 3)
        .background(Palette.ground, in: Capsule())
        .overlay(Capsule().strokeBorder(Palette.line))
    }
}

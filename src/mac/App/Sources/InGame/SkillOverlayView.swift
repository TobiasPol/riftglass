import LeagueKit
import SwiftUI

/// Minimalist HUD pill above the ability bar: big keycap to level now, compact next steps.
/// Solid background, no `Material` blur in game (GPU cost).
struct SkillOverlayView: View {
    let advice: SkillAdvice

    var body: some View {
        HStack(spacing: 7) {
            if advice.unspentPoints > 1 {
                Text(verbatim: "\(advice.unspentPoints)×")
                    .font(.figure(15))
                    .foregroundStyle(Palette.favour)
            }
            KeyCap(slot: advice.next, prominent: true)
            let upcoming = Array(advice.then.prefix(2))
            if !upcoming.isEmpty {
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Palette.tertiaryText)
                    .accessibilityHidden(true)
                HStack(spacing: 4) {
                    ForEach(Array(upcoming.enumerated()), id: \.offset) { _, slot in
                        KeyCap(slot: slot, prominent: false)
                    }
                }
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 5)
        .padding(.bottom, 7) // room for the keycaps' lower edge
        .sheet()
        .overlay(
            RoundedRectangle(cornerRadius: SheetMetrics.cornerRadius, style: .continuous)
                .strokeBorder(Palette.line)
        )
        .accessibilityElement(children: .combine)
    }
}

/// A key as it sits on the keyboard: a face plus a 2 pt lower edge, so it reads as pressable.
private struct KeyCap: View {
    let slot: SkillSlot
    let prominent: Bool

    private var side: CGFloat {
        prominent ? 30 : 20
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: prominent ? 5 : 4, style: .continuous)
        Text(slot.rawValue)
            .font(.figure(prominent ? 20 : 12))
            .foregroundStyle(prominent ? Palette.onFacet : Palette.secondaryText)
            .frame(width: side, height: side)
            .background(prominent ? Palette.facet : Palette.raised, in: shape)
            .overlay(shape.strokeBorder(prominent ? Color.clear : Palette.line))
            .background(shape.fill(prominent ? Palette.favour : Palette.line).offset(y: 2))
    }
}

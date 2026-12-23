import LeagueKit
import SwiftUI

/// Small pill above the ability bar: the ability to level now, plus the next steps of the order.
/// Solid background, no `Material` blur in game (GPU cost).
struct SkillOverlayView: View {
    let advice: SkillAdvice

    var body: some View {
        HStack(spacing: 8) {
            Text(advice.unspentPoints > 1 ? "\(advice.unspentPoints) skill points" : "Skill point")
                .font(.name(15))
                .padding(.trailing, 2)
            KeyCap(slot: advice.next, prominent: true)
            if !advice.then.isEmpty {
                Text("then").font(.label).foregroundStyle(Palette.secondaryText)
                ForEach(Array(advice.then.enumerated()), id: \.offset) { _, slot in
                    KeyCap(slot: slot, prominent: false)
                }
            }
            Text("OP.GG").font(.note).foregroundStyle(Palette.tertiaryText).padding(.leading, 2)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .sheet()
    }
}

private struct KeyCap: View {
    let slot: SkillSlot
    let prominent: Bool

    var body: some View {
        Text(slot.rawValue)
            .font(.figure(prominent ? 22 : 14))
            .frame(width: prominent ? 32 : 22, height: prominent ? 32 : 22)
            .background(prominent ? Palette.facet : Palette.raised, in: RoundedRectangle(cornerRadius: 4))
            .foregroundStyle(prominent ? Palette.onFacet : Palette.secondaryText)
    }
}

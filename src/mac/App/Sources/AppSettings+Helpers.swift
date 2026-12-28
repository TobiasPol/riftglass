import Foundation
import OverlayKit

enum ToggleShortcut: Int64, CaseIterable, Identifiable {
    case optionA = 0
    case optionG = 5
    case optionZ = 6
    case optionX = 7
    case optionM = 46

    var id: Int64 {
        rawValue
    }

    var letter: Character {
        switch self {
        case .optionA: "a"
        case .optionG: "g"
        case .optionZ: "z"
        case .optionX: "x"
        case .optionM: "m"
        }
    }

    var resolvedKeyCode: Int64 {
        KeyboardLayout.keyCode(forLetter: letter, fallback: rawValue)
    }

    var label: String {
        switch self {
        case .optionA: "⌥A"
        case .optionG: "⌥G"
        case .optionZ: "⌥Z"
        case .optionX: "⌥X"
        case .optionM: "⌥M"
        }
    }
}

extension AppSettings {
    static let knownRegions = [
        "EUW", "EUNE", "NA", "KR", "JP", "BR", "LAN", "LAS", "OCE", "TR", "RU", "SG", "TW", "VN", "ME"
    ]
    static let maxRecentGames = 10
    static let maxAugmentPickGames = 50

    var effectiveRegion: String? {
        manualRegion ?? region
    }

    var toggleShortcutLabel: String {
        ToggleShortcut(rawValue: augmentToggleKeyCode)?.label ?? "⌥A"
    }

    var resolvedAugmentToggleKeyCode: Int64 {
        ToggleShortcut(rawValue: augmentToggleKeyCode)?.resolvedKeyCode
            ?? KeyboardLayout.keyCode(forLetter: "a", fallback: HotkeyMonitor.toggleKeyCode)
    }

    func recordGame(_ summary: GameSummary) {
        let earlier = recentGames.first.map(summary.continues) == true ? recentGames.dropFirst() : recentGames[...]
        recentGames = Array(([summary] + earlier).prefix(Self.maxRecentGames))
    }

    func updateLatestGame(_ summary: GameSummary) {
        if let index = recentGames.firstIndex(where: { $0.id == summary.id }) {
            var updated = recentGames
            updated[index] = summary
            recentGames = updated
        } else {
            recordGame(summary)
        }
    }
}

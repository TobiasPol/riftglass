import CoreGraphics
import Foundation

/// Window info as reported by `CGWindowListCopyWindowInfo` (CG coordinates: origin top-left).
public struct WindowInfo: Equatable, Sendable {
    public let ownerPID: pid_t
    public let layer: Int
    public let bounds: CGRect

    public init(ownerPID: pid_t, layer: Int, bounds: CGRect) {
        self.ownerPID = ownerPID
        self.layer = layer
        self.bounds = bounds
    }

    public init?(dictionary: [String: Any]) {
        guard let pid = dictionary[kCGWindowOwnerPID as String] as? Int,
              let layer = dictionary[kCGWindowLayer as String] as? Int,
              let boundsDict = dictionary[kCGWindowBounds as String] as? NSDictionary,
              let bounds = CGRect(dictionaryRepresentation: boundsDict)
        else { return nil }
        self.init(ownerPID: pid_t(pid), layer: layer, bounds: bounds)
    }
}

/// Preferred side for docking the companion panel relative to the League client.
public enum DockEdge: String, Codable, CaseIterable, Sendable {
    case auto, right, left
}

/// The edge on which the panel was actually placed.
public enum PlacedEdge: Equatable, Sendable {
    case left, right
}

/// Result of computing a docked panel frame, including placement metadata.
public struct DockPlacement: Equatable, Sendable {
    public let frame: CGRect
    public let edge: PlacedEdge
    public let overlapsClient: Bool

    public init(frame: CGRect, edge: PlacedEdge, overlapsClient: Bool) {
        self.frame = frame
        self.edge = edge
        self.overlapsClient = overlapsClient
    }
}

/// Pure geometry for docking – no AppKit state, fully unit-testable.
public enum DockGeometry {
    public static let minimumClientSize = CGSize(width: 400, height: 300)
    private static let occlusionThreshold: CGFloat = 0.75

    /// The client window: largest normal-layer window of `pid`. Window names are empty without
    /// screen-recording permission (docs/SPIKE.md), so they are not used.
    public static func clientWindow(in windows: [WindowInfo], pid: pid_t) -> WindowInfo? {
        windows
            .filter {
                $0.ownerPID == pid && $0.layer == 0
                    && $0.bounds.width >= minimumClientSize.width && $0.bounds.height >= minimumClientSize.height
            }
            .max { $0.bounds.width * $0.bounds.height < $1.bounds.width * $1.bounds.height }
    }

    /// Largest window of `pid` across any window layer (e.g. the fullscreen game on shielding level).
    public static func largestWindow(in windows: [WindowInfo], pid: pid_t) -> WindowInfo? {
        windows
            .filter {
                $0.ownerPID == pid
                    && $0.bounds.width >= minimumClientSize.width && $0.bounds.height >= minimumClientSize.height
            }
            .max { $0.bounds.width * $0.bounds.height < $1.bounds.width * $1.bounds.height }
    }

    /// Index of the screen with the largest overlap with `rect`, falling back to `0` if non-empty.
    public static func bestScreenIndex(for rect: CGRect, in screens: [CGRect]) -> Int? {
        guard !screens.isEmpty else { return nil }
        let area = { (screen: CGRect) -> CGFloat in
            let overlap = screen.intersection(rect)
            return overlap.isNull ? 0 : overlap.width * overlap.height
        }
        guard let best = screens.enumerated().max(by: { area($0.element) < area($1.element) }),
              area(best.element) > 0
        else { return 0 }
        return best.offset
    }

    /// CG (top-left origin of the primary screen) → AppKit (bottom-left origin).
    /// Uses the height of `NSScreen.screens[0]`, never `NSScreen.main`.
    public static func appKitRect(fromCG rect: CGRect, primaryScreenHeight: CGFloat) -> CGRect {
        CGRect(x: rect.minX, y: primaryScreenHeight - rect.maxY, width: rect.width, height: rect.height)
    }

    /// Panel frame next to the client: right side if it fits, else left, else inside the right edge.
    /// Height follows the client, capped at `panelSize.height` and `screen.height`; top edges align.
    public static func panelFrame(client: CGRect, panelSize: CGSize, screen: CGRect, gap: CGFloat = 8) -> CGRect {
        let height = min(panelSize.height, min(client.height, screen.height))
        let maxY = max(screen.minY, screen.maxY - height)
        let y = min(max(screen.minY, client.maxY - height), maxY)
        let right = CGRect(x: client.maxX + gap, y: y, width: panelSize.width, height: height)
        if right.maxX <= screen.maxX, right.minX >= screen.minX {
            return right
        }
        let left = CGRect(x: client.minX - gap - panelSize.width, y: y, width: panelSize.width, height: height)
        if left.minX >= screen.minX, left.maxX <= screen.maxX {
            return left
        }
        let maxX = max(screen.minX, screen.maxX - panelSize.width)
        let x = min(max(screen.minX, client.maxX - panelSize.width - gap), maxX)
        return CGRect(x: x, y: y, width: panelSize.width, height: height)
    }

    /// Computes docked panel placement matching the client height (capped by `screen.height`).
    /// Prefers `preferredEdge`, falls back to the opposite edge, and finally inside the preferred edge.
    public static func dockedPlacement(
        client: CGRect,
        expandedWidth: CGFloat = 340,
        collapsed: Bool = false,
        collapsedWidth: CGFloat = 34,
        preferredEdge: DockEdge = .auto,
        screen: CGRect,
        gap: CGFloat = 8
    ) -> DockPlacement {
        let width = collapsed ? collapsedWidth : expandedWidth
        let height = min(client.height, screen.height)
        let maxY = max(screen.minY, screen.maxY - height)
        let y = min(max(screen.minY, client.maxY - height), maxY)
        let fits: (CGRect) -> Bool = { $0.minX >= screen.minX && $0.maxX <= screen.maxX }

        let right = CGRect(x: client.maxX + gap, y: y, width: width, height: height)
        let left = CGRect(x: client.minX - gap - width, y: y, width: width, height: height)
        if preferredEdge == .left {
            if fits(left) { return DockPlacement(frame: left, edge: .left, overlapsClient: false) }
            if fits(right) { return DockPlacement(frame: right, edge: .right, overlapsClient: false) }
            let x = max(screen.minX, min(client.minX + gap, screen.maxX - width))
            return DockPlacement(
                frame: CGRect(x: x, y: y, width: width, height: height),
                edge: .left,
                overlapsClient: true
            )
        }
        if fits(right) { return DockPlacement(frame: right, edge: .right, overlapsClient: false) }
        if fits(left) { return DockPlacement(frame: left, edge: .left, overlapsClient: false) }
        let maxX = max(screen.minX, screen.maxX - width)
        let x = min(max(screen.minX, client.maxX - width - gap), maxX)
        return DockPlacement(
            frame: CGRect(x: x, y: y, width: width, height: height),
            edge: .right,
            overlapsClient: true
        )
    }

    /// Returns true if the client window is present in `windows` (front-to-back CG order) and less
    /// than 75% occluded by normal-layer windows of other apps (ignoring `ignoringPIDs`).
    public static func isClientVisible(
        in windows: [WindowInfo],
        pid: pid_t,
        ignoringPIDs: Set<pid_t> = []
    ) -> Bool {
        guard let client = clientWindow(in: windows, pid: pid),
              let clientIndex = windows.firstIndex(of: client)
        else { return false }
        let clientArea = client.bounds.width * client.bounds.height
        guard clientArea > 0 else { return false }

        var coveredArea: CGFloat = 0
        for window in windows[..<clientIndex] {
            guard window.layer == 0,
                  window.ownerPID != pid,
                  !ignoringPIDs.contains(window.ownerPID)
            else { continue }
            let overlap = window.bounds.intersection(client.bounds)
            guard !overlap.isNull else { continue }
            let area = overlap.width * overlap.height
            if area >= clientArea * occlusionThreshold {
                return false
            }
            coveredArea = min(clientArea, coveredArea + area)
            if coveredArea >= clientArea * occlusionThreshold {
                return false
            }
        }
        return true
    }
}

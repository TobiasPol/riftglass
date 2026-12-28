import CoreGraphics
@testable import OverlayKit
import Testing

struct DockGeometryTests {
    private let screen = CGRect(x: 0, y: 0, width: 3008, height: 1692)
    private let panel = CGSize(width: 340, height: 560)

    @Test func picksLargestNormalLayerWindowOfClient() {
        let windows = [
            WindowInfo(ownerPID: 1, layer: 0, bounds: CGRect(x: 0, y: 0, width: 2000, height: 1000)), // other app
            WindowInfo(ownerPID: 7, layer: 0, bounds: CGRect(x: 0, y: 0, width: 300, height: 200)), // popup
            WindowInfo(ownerPID: 7, layer: 0, bounds: CGRect(x: 920, y: 285, width: 1600, height: 900)),
            WindowInfo(ownerPID: 7, layer: 25, bounds: CGRect(x: 0, y: 0, width: 3000, height: 1600))
        ]
        #expect(DockGeometry.clientWindow(in: windows, pid: 7)?.bounds == CGRect(
            x: 920,
            y: 285,
            width: 1600,
            height: 900
        ))
        #expect(DockGeometry.clientWindow(in: windows, pid: 99) == nil)
    }

    @Test func convertsRecordedSpikeBounds() {
        // Spike: CG (920, 285, 1600×900) on a 1692 pt high primary screen → AppKit y = 507.
        let rect = DockGeometry.appKitRect(
            fromCG: CGRect(x: 920, y: 285, width: 1600, height: 900),
            primaryScreenHeight: 1692
        )
        #expect(rect == CGRect(x: 920, y: 507, width: 1600, height: 900))
    }

    @Test func docksRightAlignedToTop() {
        let client = CGRect(x: 100, y: 500, width: 1600, height: 900)
        let frame = DockGeometry.panelFrame(client: client, panelSize: panel, screen: screen)
        #expect(frame == CGRect(x: 1708, y: 840, width: 340, height: 560))
    }

    @Test func fallsBackToLeftThenInside() {
        let nearRight = CGRect(x: 1300, y: 500, width: 1600, height: 900)
        #expect(DockGeometry.panelFrame(client: nearRight, panelSize: panel, screen: screen).maxX == 1292)
        let fullWidth = CGRect(x: 0, y: 0, width: 3008, height: 1692)
        let inside = DockGeometry.panelFrame(client: fullWidth, panelSize: panel, screen: screen)
        #expect(inside.maxX == 3000)
        #expect(screen.contains(inside))
    }

    @Test func heightIsCappedByClient() {
        let small = CGRect(x: 100, y: 100, width: 1024, height: 400)
        #expect(DockGeometry.panelFrame(client: small, panelSize: panel, screen: screen).height == 400)
    }

    @Test func panelFrameClampsWhenClientOverhangsScreenEdges() {
        let offTopAndRight = CGRect(x: 2000, y: 1200, width: 1400, height: 900)
        let topClamped = DockGeometry.panelFrame(client: offTopAndRight, panelSize: panel, screen: screen)
        #expect(screen.contains(topClamped))
        #expect(topClamped.maxY == screen.maxY)

        let offBottom = CGRect(x: 100, y: -300, width: 1600, height: 700)
        let bottomClamped = DockGeometry.panelFrame(client: offBottom, panelSize: panel, screen: screen)
        #expect(screen.contains(bottomClamped))
        #expect(bottomClamped.minY == screen.minY)
    }

    @Test func bestScreenIndexPicksLargestOverlap() {
        let screens = [
            CGRect(x: 0, y: 0, width: 1920, height: 1080),
            CGRect(x: 1920, y: 0, width: 2560, height: 1440)
        ]
        // 1 pt sliver on primary screen, bulk on secondary screen.
        let mostlySecond = CGRect(x: 1919, y: 100, width: 1600, height: 900)
        #expect(DockGeometry.bestScreenIndex(for: mostlySecond, in: screens) == 1)
        #expect(DockGeometry.bestScreenIndex(for: CGRect(x: -5000, y: 0, width: 100, height: 100), in: screens) == 0)
        #expect(DockGeometry.bestScreenIndex(for: mostlySecond, in: []) == nil)
    }

    @Test func largestWindowFindsShieldingLayerWindow() {
        let windows = [
            WindowInfo(ownerPID: 5, layer: 0, bounds: CGRect(x: 0, y: 0, width: 100, height: 100)),
            WindowInfo(ownerPID: 5, layer: 2_147_483_628, bounds: CGRect(x: 0, y: 0, width: 3440, height: 1440))
        ]
        #expect(DockGeometry.largestWindow(in: windows, pid: 5)?.bounds.width == 3440)
    }

    @Test func dockedPlacementMatchesClientHeightAndHonorsEdgePreference() {
        let client = CGRect(x: 600, y: 200, width: 1600, height: 900)
        let right = DockGeometry.dockedPlacement(client: client, preferredEdge: .auto, screen: screen)
        #expect(right.edge == .right)
        #expect(!right.overlapsClient)
        #expect(right.frame == CGRect(x: 2208, y: 200, width: 340, height: 900))

        let left = DockGeometry.dockedPlacement(client: client, preferredEdge: .left, screen: screen)
        #expect(left.edge == .left)
        #expect(!left.overlapsClient)
        #expect(left.frame == CGRect(x: 252, y: 200, width: 340, height: 900))

        let collapsed = DockGeometry.dockedPlacement(
            client: client, collapsed: true, collapsedWidth: 34, preferredEdge: .right, screen: screen
        )
        #expect(collapsed.frame.width == 34)
        #expect(collapsed.frame.height == 900)

        let laptop = CGRect(x: 0, y: 0, width: 1512, height: 900)
        let overlap = DockGeometry.dockedPlacement(
            client: CGRect(x: 100, y: 0, width: 1280, height: 720), preferredEdge: .right, screen: laptop
        )
        #expect(overlap.overlapsClient)
        #expect(overlap.edge == .right)
        #expect(laptop.contains(overlap.frame))
    }

    @Test func isClientVisibleChecksZOrderOcclusionAndIgnoredPIDs() {
        let client = WindowInfo(ownerPID: 10, layer: 0, bounds: CGRect(x: 100, y: 100, width: 1200, height: 800))
        let secondMonitor = WindowInfo(
            ownerPID: 20, layer: 0, bounds: CGRect(x: 2000, y: 100, width: 1000, height: 800)
        )
        let ownSettings = WindowInfo(ownerPID: 99, layer: 0, bounds: CGRect(x: 100, y: 100, width: 1200, height: 800))
        let coveringApp = WindowInfo(ownerPID: 30, layer: 0, bounds: CGRect(x: 100, y: 100, width: 1100, height: 750))

        #expect(DockGeometry.isClientVisible(in: [secondMonitor, client], pid: 10))
        #expect(DockGeometry.isClientVisible(in: [ownSettings, client], pid: 10, ignoringPIDs: [99]))
        #expect(!DockGeometry.isClientVisible(in: [coveringApp, client], pid: 10))
        #expect(DockGeometry.isClientVisible(in: [client, coveringApp], pid: 10))
        #expect(!DockGeometry.isClientVisible(in: [secondMonitor], pid: 10))
    }
}

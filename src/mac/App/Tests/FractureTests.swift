@testable import Riftglass
import SwiftUI
import Testing

struct FractureTests {
    @Test func theSideWithTheBetterWinRateGetsMoreRoom() {
        #expect(Fracture.position(winRate: 0.53) > 0.5)
        #expect(Fracture.position(winRate: 0.47) < 0.5)
        #expect(Fracture.position(winRate: nil) == 0.5)
    }

    /// Both names have to stay readable, however lopsided a matchup with few games is.
    @Test func extremeWinRatesLeaveRoomForBothChampions() {
        #expect(abs(Fracture.position(winRate: 1) - 0.68) < 0.001)
        #expect(abs(Fracture.position(winRate: 0) - 0.32) < 0.001)
    }
}

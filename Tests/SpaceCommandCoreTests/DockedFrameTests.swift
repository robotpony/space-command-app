import CoreGraphics
import Testing
@testable import SpaceCommandCore

@Suite struct DockedFrameTests {
    /// A 1440×900 screen, with a 25 pt menu bar and a 70 pt Dock.
    let visible = CGRect(x: 0, y: 70, width: 1440, height: 805)

    @Test func fullHeightIsFlushOnItsSide() {
        #expect(DockedFrame.frame(in: visible, left: false, width: 380)
            == CGRect(x: 1060, y: 70, width: 380, height: 805))
        #expect(DockedFrame.frame(in: visible, left: true, width: 380)
            == CGRect(x: 0, y: 70, width: 380, height: 805))
    }

    @Test func onlyTheInnerEdgeKeepsItDocked() {
        // Docked right, flush at x 1440, y 70 to 875.
        #expect(DockedFrame.staysDocked(CGRect(x: 900, y: 70, width: 540, height: 805), in: visible, left: false))
        #expect(!DockedFrame.staysDocked(CGRect(x: 1060, y: 70, width: 300, height: 805), in: visible, left: false))
        #expect(!DockedFrame.staysDocked(CGRect(x: 1060, y: 70, width: 380, height: 600), in: visible, left: false))
        #expect(!DockedFrame.staysDocked(CGRect(x: 1060, y: 200, width: 380, height: 675), in: visible, left: false))
        // Docked left, flush at x 0.
        #expect(DockedFrame.staysDocked(CGRect(x: 0, y: 70, width: 540, height: 805), in: visible, left: true))
        #expect(!DockedFrame.staysDocked(CGRect(x: 80, y: 70, width: 300, height: 805), in: visible, left: true))
    }

    @Test func aBottomOffTheScreenShortensIt() {
        // In reach: left alone, even with its top over the menu bar.
        let fine = CGRect(x: 500, y: 70, width: 380, height: 900)
        #expect(DockedFrame.shortened(fine, toFit: visible) == fine)
        // Below: the top stays, and it shortens to the bottom of the usable area.
        #expect(DockedFrame.shortened(CGRect(x: 500, y: -98, width: 380, height: 800), toFit: visible)
            == CGRect(x: 500, y: 70, width: 380, height: 632))
        // Too short to fit: held at the minimum, so the top moves up.
        #expect(DockedFrame.shortened(CGRect(x: 500, y: -300, width: 380, height: 500), toFit: visible)
            == CGRect(x: 500, y: 70, width: 380, height: DockedFrame.minHeight))
        // Already short: it keeps its height and moves up.
        #expect(DockedFrame.shortened(CGRect(x: 500, y: -300, width: 380, height: 200), toFit: visible)
            == CGRect(x: 500, y: 70, width: 380, height: 200))
        // Taller than the room, its top over the menu bar: no taller than the room.
        #expect(DockedFrame.shortened(CGRect(x: 500, y: 0, width: 380, height: 1400), toFit: visible)
            == CGRect(x: 500, y: 70, width: 380, height: 805))
    }

    @Test func draggingTheTopEdgeMovesOnlyTheTop() {
        let visible = CGRect(x: 0, y: 0, width: 2560, height: 1410)
        let panel = CGRect(x: 100, y: 200, width: 437, height: 800)
        #expect(DockedFrame.frame(panel, topAt: 1100, in: visible) == CGRect(x: 100, y: 200, width: 437, height: 900))
        #expect(DockedFrame.frame(panel, topAt: 900, in: visible) == CGRect(x: 100, y: 200, width: 437, height: 700))
        // Stops at the menu bar, and at the shortest it gets.
        #expect(DockedFrame.frame(panel, topAt: 1500, in: visible).maxY == 1410)
        #expect(DockedFrame.frame(panel, topAt: 300, in: visible).height == DockedFrame.minHeight)
        // Never grows just because it's already short.
        let short = CGRect(x: 0, y: 0, width: 437, height: 200)
        #expect(DockedFrame.frame(short, topAt: 100, in: visible).height == 200)
    }

    @Test func cornersAgainstTheScreenAreSquare() {
        let full = DockedFrame.frame(in: visible, left: false, width: 380)
        #expect(DockedFrame.squareCorners(of: full, in: visible, left: false)
            == .init(topLeft: false, topRight: true, bottomLeft: false, bottomRight: true, flushTop: true, flushBottom: true))
        let short = CGRect(x: 0, y: 375, width: 380, height: 500)
        #expect(DockedFrame.squareCorners(of: short, in: visible, left: true)
            == .init(topLeft: true, topRight: false, bottomLeft: true, bottomRight: false, flushTop: true, flushBottom: false))
    }

    @Test func keepInFront() {
        #expect(KeepInFront(oldSwitch: true) == .always)
        #expect(KeepInFront(oldSwitch: false) == .whenDocked)
        #expect(!KeepInFront.never.floats(docked: true))
        #expect(KeepInFront.whenDocked.floats(docked: true))
        #expect(!KeepInFront.whenDocked.floats(docked: false))
        #expect(KeepInFront.always.floats(docked: false))
    }
}

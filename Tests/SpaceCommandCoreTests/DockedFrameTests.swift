import CoreGraphics
import Testing
@testable import SpaceCommandCore

@Suite struct DockedFrameTests {
    /// A 1440×900 screen, with a 25 pt menu bar and a 70 pt Dock.
    let visible = CGRect(x: 0, y: 70, width: 1440, height: 805)

    @Test func fullHeightIsFlushOnItsSide() {
        #expect(DockedFrame.frame(in: visible, left: false, width: 380, height: nil)
            == CGRect(x: 1060, y: 70, width: 380, height: 805))
        #expect(DockedFrame.frame(in: visible, left: true, width: 380, height: nil)
            == CGRect(x: 0, y: 70, width: 380, height: 805))
    }

    @Test func aKeptHeightHangsFromItsTop() {
        let frame = DockedFrame.frame(in: visible, left: false, width: 380, height: .init(top: 100, height: 500))
        #expect(frame == CGRect(x: 1060, y: 275, width: 380, height: 500))
    }

    @Test func aKeptHeightIsClampedToASmallerScreen() {
        let small = CGRect(x: 0, y: 0, width: 1280, height: 600)
        let frame = DockedFrame.frame(in: small, left: true, width: 380, height: .init(top: 300, height: 500))
        #expect(frame == CGRect(x: 0, y: 0, width: 380, height: 500))
        let tall = DockedFrame.frame(in: small, left: true, width: 380, height: .init(top: 0, height: 900))
        #expect(tall.height == 600)
    }

    @Test func draggingTheBottomUpKeepsTheTop() {
        let dragged = CGRect(x: 1060, y: 300, width: 380, height: 575)
        #expect(DockedFrame.height(after: dragged, in: visible) == .init(top: 0, height: 575))
    }

    @Test func draggingTheTopDownKeepsTheBottom() {
        let dragged = CGRect(x: 1060, y: 70, width: 380, height: 600)
        #expect(DockedFrame.height(after: dragged, in: visible) == .init(top: 205, height: 600))
    }

    @Test func edgesLetGoNearTheScreenGoFlush() {
        #expect(DockedFrame.height(after: CGRect(x: 1060, y: 80, width: 380, height: 785), in: visible) == nil)
        #expect(DockedFrame.height(after: CGRect(x: 1060, y: 82, width: 380, height: 500), in: visible)
            == .init(top: 293, height: 512))
    }

    @Test func tooShortIsHeldAtTheMinimum() {
        let dragged = CGRect(x: 1060, y: 600, width: 380, height: 100)
        #expect(DockedFrame.height(after: dragged, in: visible)?.height == DockedFrame.minHeight)
    }

    @Test func cornersAgainstTheScreenAreSquare() {
        let full = DockedFrame.frame(in: visible, left: false, width: 380, height: nil)
        #expect(DockedFrame.squareCorners(of: full, in: visible, left: false)
            == .init(topLeft: false, topRight: true, bottomLeft: false, bottomRight: true, flushTop: true, flushBottom: true))
        let short = DockedFrame.frame(in: visible, left: true, width: 380, height: .init(top: 0, height: 500))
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

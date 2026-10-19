import CoreGraphics
import Testing
@testable import SpaceCommandCore

@Suite struct PanelToggleTests {
    static let panelNumber = 7
    static let panel = PanelToggle.Window(number: panelNumber, bounds: CGRect(x: 1532, y: 33, width: 380, height: 1040), layer: 0)
    static let editor = PanelToggle.Window(number: 3, bounds: CGRect(x: 200, y: 33, width: 1500, height: 1000), layer: 0)
    static let dock = PanelToggle.Window(number: 1, bounds: CGRect(x: 0, y: 1050, width: 1920, height: 30), layer: 20)

    func decide(here: Bool = true, onScreen: [PanelToggle.Window]?, isKey: Bool = false,
                broughtForward: Bool = false) -> PanelToggle {
        PanelToggle.decide(panel: Self.panelNumber, here: here, onScreen: onScreen, isKey: isKey,
                           broughtForward: broughtForward)
    }

    /// The overnight bug: up, uncovered, but no longer key. It used to be
    /// brought forward, which showed nothing, on every click.
    @Test func uncoveredButNotKeyHides() {
        #expect(decide(onScreen: [Self.panel], isKey: false) == .hide)
    }

    @Test func coveredIsBroughtForward() {
        #expect(decide(onScreen: [Self.editor, Self.panel]) == .bringForward)
    }

    @Test func aWindowBelowDoesntCover() {
        #expect(decide(onScreen: [Self.panel, Self.editor]) == .hide)
    }

    @Test func higherLevelsDontCover() {
        let overlay = PanelToggle.Window(number: 9, bounds: CGRect(x: 0, y: 0, width: 1920, height: 1080), layer: 25)
        #expect(decide(onScreen: [Self.dock, overlay, Self.panel]) == .hide)
    }

    @Test func invisibleAndBarelyTouchingWindowsDontCover() {
        let clear = PanelToggle.Window(number: 4, bounds: Self.editor.bounds, layer: 0, alpha: 0)
        let edge = PanelToggle.Window(number: 5, bounds: CGRect(x: 1000, y: 33, width: 536, height: 400), layer: 0)
        #expect(decide(onScreen: [clear, edge, Self.panel]) == .hide)
    }

    /// A second click after a bring-forward that changed nothing hides it,
    /// so the mark never gets stuck.
    @Test func stillCoveredAfterBringingForwardHides() {
        #expect(decide(onScreen: [Self.editor, Self.panel], broughtForward: true) == .hide)
    }

    @Test func notHereComesHere() {
        #expect(decide(here: false, onScreen: [Self.panel], isKey: true) == .bringHere)
    }

    /// AppKit says it's on this desktop, but the window server doesn't have
    /// it on screen: a stale desktop after sleep.
    @Test func missingFromTheScreenComesHere() {
        #expect(decide(onScreen: [Self.editor]) == .bringHere)
    }

    @Test(arguments: [(true, PanelToggle.hide), (false, .bringForward)])
    func withoutAListKeyDecides(isKey: Bool, expected: PanelToggle) {
        #expect(decide(onScreen: nil, isKey: isKey) == expected)
    }
}

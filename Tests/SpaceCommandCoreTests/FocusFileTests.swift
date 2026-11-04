import Foundation
import Testing
@testable import SpaceCommandCore

@Suite struct FocusFileTests {
    private let at = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func theFormatOtherToolsRead() throws {
        let file = FocusFile(at: at, focus: .init(title: "Ship it", project: "w42", folder: "/p/w42", file: "/p/w42/PLAN.md", line: 12))
        let json = try #require(String(data: try file.encoded(), encoding: .utf8))
        #expect(json == #"{"at":"2027-01-15T08:00:00Z","focus":{"file":"/p/w42/PLAN.md","folder":"/p/w42","line":12,"project":"w42","title":"Ship it"}}"#)
        #expect(FocusFile.decoded(Data(json.utf8)) == file)
    }

    @Test func noFocusLeavesItOut() throws {
        let json = try #require(String(data: try FocusFile(at: at, focus: nil).encoded(), encoding: .utf8))
        #expect(json == #"{"at":"2027-01-15T08:00:00Z"}"#)
    }

    @Test func somethingElseInTheFileIsNoFile() {
        #expect(FocusFile.decoded(Data("nonsense".utf8)) == nil)
    }
}

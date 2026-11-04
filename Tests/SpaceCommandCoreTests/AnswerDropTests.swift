import Foundation
import Testing
@testable import SpaceCommandCore

@Suite struct AnswerDropTests {
    private let at = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func theMarkersPathAndSenderSayWhere() throws {
        let drop = try #require(AnswerDrop.make(caption: "␣⌘ Questions · commander · 2026-11-04 · in ~/projects/w42", answers: "1. Yes",
                                                filedFolder: "/elsewhere", home: "/Users/me", at: at))
        #expect(drop.folder == "/Users/me/projects/w42")
        #expect(drop.session == "commander")
    }

    @Test func aScopeByNameFallsBackToTheFiledFolder() throws {
        let drop = try #require(AnswerDrop.make(caption: "␣⌘ Questions · in w42", answers: "1. Yes",
                                                filedFolder: "/Users/me/projects/w42", home: "/Users/me", at: at))
        #expect(drop.folder == "/Users/me/projects/w42")
        #expect(drop.session == nil)
    }

    @Test func nothingToSendOrNowhereToSendIt() {
        #expect(AnswerDrop.make(caption: "␣⌘ Questions · in ~/w42", answers: "", filedFolder: nil, home: "/h", at: at) == nil)
        #expect(AnswerDrop.make(caption: "␣⌘ Questions", answers: "1. Yes", filedFolder: nil, home: "/h", at: at) == nil)
    }

    @Test func theFilesFormatIsWhatScReads() throws {
        let drop = AnswerDrop(at: at, folder: "/w42", session: "commander", caption: nil, answers: "1. Yes")
        let json = try #require(String(data: try drop.encoded(), encoding: .utf8))
        #expect(json == #"{"answers":"1. Yes","at":"2027-01-15T08:00:00Z","folder":"/w42","session":"commander"}"#)
    }
}

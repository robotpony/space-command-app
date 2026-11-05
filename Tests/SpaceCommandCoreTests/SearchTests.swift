import Testing
@testable import SpaceCommandCore

struct SearchTests {
    @Test func everyWordMustTurnUpInSomeField() {
        let search = SearchQuery("  café   API ")
        #expect(search.terms == ["café", "API"])
        #expect(search.matches(["Cafe menu", "#api"]))
        #expect(!search.matches(["Cafe menu"]))
        #expect(SearchQuery(" ").isEmpty)
    }

    @Test func aQueryNarrowsOneWhoseWordsAreInsideItsOwn() {
        #expect(SearchQuery("sea").narrows(SearchQuery("se")))
        #expect(SearchQuery("se a").narrows(SearchQuery("se")))
        #expect(SearchQuery("Café x").narrows(SearchQuery("CAFE")))
        #expect(!SearchQuery("se").narrows(SearchQuery("sea")))
        #expect(!SearchQuery("ab").narrows(SearchQuery("ab c")))
    }

    @Test func rangesJoinOverlapsAndPiecesMarkThem() {
        let search = SearchQuery("ab bc x")
        let text = "abcd x"
        #expect(search.offsets(in: text) == [0..<3, 5..<6])
        #expect(search.pieces(of: text).map(\.text) == ["abc", "d ", "x"])
        #expect(search.pieces(of: text).map(\.found) == [true, false, true])
        #expect(SearchQuery("zz").pieces(of: "abc").map(\.found) == [false])
    }

    @Test func fieldsReadTheTextAsShown() {
        let fields = SearchQuery.fields(of: "Ask @dana about **FSEvents** #p1 #todo")
        #expect(fields.first?.contains("about FSEvents") == true)
        #expect(fields.first?.contains("#") == false)
        #expect(Array(fields.dropFirst()) == ["#p1", "@dana"])
    }
}

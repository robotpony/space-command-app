import CryptoKit
import Foundation
import Testing
@testable import SpaceCommandLicence

/// A key pair for these tests only, never the real one.
let testPrivateKey = Data(repeating: 7, count: 32)
let testPublicKey = try! Curve25519.Signing.PrivateKey(rawRepresentation: testPrivateKey).publicKey.rawRepresentation
let issuer = try! LicenceIssuer(keyID: 1, privateKey: testPrivateKey)
let reader = LicenceReader(publicKeys: [1: testPublicKey], revoked: ["refunded-42"])
let issued = Date(timeIntervalSince1970: 20_382 * 86_400)  // 2025-10-21

func key(_ edition: Edition = .personal, seats: Int = 1, order: String = "ord-1001",
         name: String = "Bruce Alderson", email: String = "bruce@example.com") throws -> String {
    try issuer.issue(edition: edition, seats: seats, issued: issued, order: order, name: name, email: email)
}

/// A key's bytes, and its text again after changing them.
func bytes(of key: String) throws -> [UInt8] {
    try #require(KeyFormat.bytes(base64url: key.dropFirst("SPACECOMMAND-1-".count)))
}

@Suite struct LicenceReaderTests {
    @Test(arguments: Edition.allCases) func readsEachEdition(_ edition: Edition) throws {
        let text = try key(edition, seats: edition == .team ? 10 : 1)
        let licence = try reader.read(text).get()
        #expect(licence.edition == edition)
        #expect(licence.seats == (edition == .team ? 10 : 1))
        #expect(licence.issued == issued)
        #expect(licence.order == "ord-1001")
        #expect(licence.name == "Bruce Alderson")
        #expect(licence.email == "bruce@example.com")
        #expect(licence.keyID == 1)
        #expect(licence.text == text)
    }

    @Test func keyTextLooksAsDesigned() throws {
        let text = try key()
        #expect(text.hasPrefix("SPACECOMMAND-1-"))
        #expect(text.dropFirst(15).allSatisfy { KeyFormat.base64urlAlphabet.contains($0) })
        #expect(text.count < 200)
    }

    @Test func namesWithAccentsAndEmoji() throws {
        let licence = try reader.read(key(name: "Zoë Côté-Ångström 🚀", email: "zoë@例え.jp")).get()
        #expect(licence.name == "Zoë Côté-Ångström 🚀")
        #expect(licence.email == "zoë@例え.jp")
    }

    @Test func readsTheLink() throws {
        let text = try key()
        #expect(try reader.read(LicenceIssuer.link(for: text)).get().text == text)
    }

    @Test func readsAKeyWrappedInsideAnEmail() throws {
        let text = try key()
        var wrapped = ""
        for (index, character) in text.enumerated() {
            if index > 0, index % 40 == 0 { wrapped += index % 80 == 0 ? "\r\n" : "\n  " }
            wrapped.append(character)
        }
        let email = """
        Thanks for buying Space Command!

        Click to add it: spacecommand://licence?key=\(wrapped)

        Or paste this key into Settings › Licence:
        \(wrapped)
        Thanks, Bruce
        """
        let licence = try reader.read(email).get()
        #expect(licence.text == text)
    }

    @Test func ignoresWordsJoinedToTheKeysEnd() throws {
        let text = try key()
        for tail in ["Thanks", "a", "ab", "abc", "-_x"] {
            #expect(try reader.read(text + "\n" + tail).get().text == text, "tail: \(tail)")
        }
    }

    @Test func noKey() {
        #expect(reader.read("") == .failure(.notFound))
        #expect(reader.read("Here's my key: SC-4F7Q-XXXX") == .failure(.notFound))
    }

    @Test func aNewerFormat() {
        #expect(reader.read("SPACECOMMAND-2-AAAAAAAAAAAAAAAA") == .failure(.newerFormat(2)))
    }

    @Test func cutShort() throws {
        let text = try key()
        #expect(reader.read(String(text.dropLast(30))) == .failure(.changed))
        #expect(reader.read("SPACECOMMAND-1-") == .failure(.changed))
        #expect(reader.read("SPACECOMMAND-") == .failure(.changed))
    }

    @Test func anotherProduct() throws {
        var bytes = try bytes(of: key())
        bytes[0] = UInt8(ascii: "X")
        #expect(reader.read("SPACECOMMAND-1-" + KeyFormat.base64url(bytes)) == .failure(.otherProduct))
    }

    @Test func everyChangedByteFails() throws {
        let original = try bytes(of: key(.team, seats: 10))
        for index in original.indices {
            var bytes = original
            bytes[index] ^= 0x01
            let result = reader.read("SPACECOMMAND-1-" + KeyFormat.base64url(bytes))
            switch result {
            case .success: Issue.record("byte \(index) changed, but the key still read")
            case .failure(let problem):
                switch index {
                case 0, 1: #expect(problem == .otherProduct, "byte \(index)")
                case 3: #expect(problem == .revoked, "byte \(index)")  // key ID 0: a retired pair
                default: #expect(problem == .changed, "byte \(index)")
                }
            }
        }
    }

    @Test func revokedOrder() throws {
        #expect(reader.read(try key(order: "refunded-42")) == .failure(.revoked))
    }

    @Test func keyPairs() throws {
        let later = try LicenceIssuer(keyID: 2, privateKey: Data(repeating: 9, count: 32))
        let fromLater = try later.issue(edition: .personal, order: "o", name: "n", email: "e")
        #expect(reader.read(fromLater) == .failure(.newerFormat(1)))

        let retired = LicenceReader(publicKeys: [2: Data(repeating: 1, count: 32)], revoked: [])
        #expect(retired.read(try key()) == .failure(.revoked))

        let nothingPublished = LicenceReader(publicKeys: [:], revoked: [])
        #expect(nothingPublished.read(try key()) == .failure(.newerFormat(1)))
    }

    @Test func aSignedEditionThisBuildDoesntKnow() throws {
        let fields = KeyFormat.Fields(keyID: 1, edition: 9, seats: 1, issuedDay: 1, order: "o", name: "n", email: "e")
        let signed = try #require(KeyFormat.signedBytes(fields))
        let signature = try Curve25519.Signing.PrivateKey(rawRepresentation: testPrivateKey)
            .signature(for: KeyFormat.message(signed))
        #expect(reader.read(KeyFormat.text(signed + Array(signature))) == .failure(.newerFormat(1)))
    }

    @Test func aSignatureOverTheBareFieldsFails() throws {
        // Signed without the domain prefix, as a signature made for something else would be.
        let fields = KeyFormat.Fields(keyID: 1, edition: 1, seats: 1, issuedDay: 1, order: "o", name: "n", email: "e")
        let signed = try #require(KeyFormat.signedBytes(fields))
        let signature = try Curve25519.Signing.PrivateKey(rawRepresentation: testPrivateKey).signature(for: Data(signed))
        #expect(reader.read(KeyFormat.text(signed + Array(signature))) == .failure(.changed))
    }
}

@Suite struct LicenceIssuerTests {
    @Test func refusesLongFieldsAndBadSeats() throws {
        #expect(throws: LicenceIssuer.Problem.tooLong("name")) { try key(name: String(repeating: "é", count: 128)) }
        #expect(throws: LicenceIssuer.Problem.seats(0)) { try key(seats: 0) }
        #expect(throws: LicenceIssuer.Problem.badPrivateKey) { try LicenceIssuer(keyID: 1, privateKey: Data([1, 2])) }
        _ = try key(name: String(repeating: "é", count: 127))  // 254 bytes fits
    }

    @Test func newKeyPairsSignAndCheck() throws {
        let pair = LicenceIssuer.newKeyPair()
        let text = try LicenceIssuer(keyID: 3, privateKey: pair.privateKey)
            .issue(edition: .beta, order: "beta-1", name: "Tester", email: "t@example.com")
        let licence = try LicenceReader(publicKeys: [3: pair.publicKey], revoked: []).read(text).get()
        #expect(licence.edition == .beta)
    }

    @Test func editionNames() {
        #expect(Edition(name: "Beta") == .beta)
        #expect(Edition(name: "gold") == nil)
        #expect(Edition.allCases.map(\.name) == ["personal", "team", "beta", "comp"])
    }
}

@Suite struct DemoLimitTests {
    let active = ["a", "b", "c", "d", "e", "f", "g"]

    @Test func followsOne() {
        #expect(DemoLimit.projects == 1)
    }

    @Test func mostActiveFirst() {
        #expect(DemoLimit.followed(byActivity: active, picked: []) == ["a"])
    }

    @Test func pickComesFirst() {
        #expect(DemoLimit.followed(byActivity: active, picked: ["g", "f"]) == ["g"])
    }

    @Test func staysSteadyWhenActivityShifts() {
        let saved = DemoLimit.followed(byActivity: active, picked: [])
        #expect(DemoLimit.followed(byActivity: active.reversed(), picked: saved) == saved)
    }

    @Test func dropsGonePicksAndNeverExceedsOne() {
        #expect(DemoLimit.followed(byActivity: active, picked: ["gone", "c", "a"]) == ["c"])
        #expect(DemoLimit.followed(byActivity: active, picked: ["gone"]) == ["a"])
        #expect(DemoLimit.followed(byActivity: [], picked: ["gone"]).isEmpty)
    }
}

@Suite struct KeyTermTests {
    var pacific: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Vancouver")!
        return calendar
    }

    /// Noon, Vancouver time, on that day.
    func noon(_ year: Int, _ month: Int, _ day: Int) -> Date {
        pacific.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    @Test func aBetaKeyRunsAYearFromItsIssueDay() throws {
        let licence = try reader.read(try key(.beta)).get()
        // Issued 2025-10-21, so its last day is 2026-10-21.
        let last = try #require(KeyTerm.lastDay(of: licence))
        #expect(Calendar.utc.dateComponents([.year, .month, .day], from: last) == DateComponents(year: 2026, month: 10, day: 21))
        #expect(KeyTerm.runs(licence, on: noon(2025, 10, 21), major: 0, calendar: pacific))
        #expect(KeyTerm.runs(licence, on: noon(2026, 10, 21), major: 1, calendar: pacific))
        // Late on its last day in Vancouver, already the next day in UTC: still its last day.
        let lateLastDay = pacific.date(from: DateComponents(year: 2026, month: 10, day: 21, hour: 23, minute: 30))!
        #expect(KeyTerm.runs(licence, on: lateLastDay, major: 0, calendar: pacific))
        #expect(!KeyTerm.runs(licence, on: noon(2026, 10, 22), major: 0, calendar: pacific))
    }

    @Test func aBetaKeyStopsAtTwoPointOh() throws {
        let licence = try reader.read(try key(.beta)).get()
        #expect(!KeyTerm.runs(licence, on: noon(2025, 10, 22), major: 2, calendar: pacific))
    }

    @Test(arguments: [Edition.personal, .team, .comp]) func otherKeysNeverEnd(_ edition: Edition) throws {
        let licence = try reader.read(try key(edition, seats: edition == .team ? 10 : 1)).get()
        #expect(KeyTerm.lastDay(of: licence) == nil)
        #expect(KeyTerm.runs(licence, on: noon(2040, 1, 1), major: 3, calendar: pacific))
    }

    @Test func majorVersions() {
        #expect(KeyTerm.major(of: "0.168.6") == 0)
        #expect(KeyTerm.major(of: "2.0.0") == 2)
    }
}

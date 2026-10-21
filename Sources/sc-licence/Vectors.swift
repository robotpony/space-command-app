import Foundation
import SpaceCommandLicence

/// The shared test vectors: keys and what reading each should give, signed
/// with a key pair committed for tests only (never the real one). The Swift
/// tests read them, and so will the PHP signer's, so the two can't drift.
enum LicenceVectors {
    /// Test key pair 1's private key. Public on purpose: never published in
    /// `LicenceKeys`.
    static let testPrivateKey = Data(repeating: 7, count: 32)
    static let revokedOrder = "revoked-1"
    /// 2026-10-21, as days since 1970.
    static let issuedDay = 20_747

    struct Case: Encodable {
        var name: String
        var input: String
        /// What a valid key reads as.
        var licence: Fields?
        /// The bytes its signature covers, after the domain prefix, in hex:
        /// what the PHP signer must produce from `licence` byte for byte.
        var signedHex: String?
        /// The problem's name, for a key that doesn't check out.
        var problem: String?
    }

    struct Fields: Encodable {
        var edition: String
        var seats: Int
        var issuedDay: Int
        var order: String
        var name: String
        var email: String
        var keyID: Int
    }

    struct File: Encodable {
        var about = "Licence key test vectors, from sc-licence vectors. Signed with a test key pair; never a real key."
        var signedPrefix = "space-command-licence-v1\\0"
        var publicKeys: [String: String]
        var revoked: [String]
        var cases: [Case]
    }

    static func make() throws -> Data {
        let issuer = try LicenceIssuer(keyID: 1, privateKey: testPrivateKey)
        let issued = Date(timeIntervalSince1970: TimeInterval(issuedDay) * 86_400)
        var cases: [Case] = []

        func valid(_ name: String, _ edition: Edition, seats: Int = 1, order: String,
                   person: String = "Ada Lovelace", email: String = "ada@example.com") throws -> String {
            let key = try issuer.issue(edition: edition, seats: seats, issued: issued, order: order, name: person, email: email)
            let bytes = keyBytes(key)
            cases.append(Case(
                name: name, input: key,
                licence: Fields(edition: edition.name, seats: seats, issuedDay: issuedDay, order: order,
                                name: person, email: email, keyID: 1),
                signedHex: hex(bytes.dropLast(64))))
            return key
        }
        func invalid(_ name: String, _ input: String, _ problem: String) {
            cases.append(Case(name: name, input: input, problem: problem))
        }

        let personal = try valid("personal", .personal, order: "ord-1001")
        _ = try valid("team of ten", .team, seats: 10, order: "ord-1002")
        _ = try valid("beta", .beta, order: "beta-20261021-1")
        _ = try valid("comp", .comp, order: "comp-20261021-1")
        _ = try valid("accents and emoji", .personal, order: "ord-1003",
                      person: "Zoë Côté-Ångström 🚀", email: "zoë@例え.jp")

        cases.append(Case(name: "the link", input: LicenceIssuer.link(for: personal),
                          licence: cases[0].licence, signedHex: cases[0].signedHex))
        let wrapped = stride(from: 0, to: personal.count, by: 40).map { start in
            let from = personal.index(personal.startIndex, offsetBy: start)
            return String(personal[from..<(personal.index(from, offsetBy: 40, limitedBy: personal.endIndex) ?? personal.endIndex)])
        }.joined(separator: "\r\n")
        cases.append(Case(name: "wrapped in an email",
                          input: "Thanks for buying Space Command!\n\nYour key:\n\(wrapped)\nThanks, Bruce\n",
                          licence: cases[0].licence, signedHex: cases[0].signedHex))

        invalid("revoked order", try issuer.issue(edition: .personal, issued: issued, order: revokedOrder,
                                                  name: "Ada Lovelace", email: "ada@example.com"), "revoked")
        invalid("no key", "Here's my key: SC-4F7Q-XXXX", "notFound")
        invalid("newer format", "SPACECOMMAND-2-AAAAAAAAAAAAAAAA", "newerFormat")
        invalid("cut short", String(personal.dropLast(30)), "changed")

        var bytes = keyBytes(personal)
        bytes[bytes.count - 1] ^= 1
        invalid("changed signature", text(bytes), "changed")
        bytes = keyBytes(personal)
        bytes[12] ^= 1  // the order's first character
        invalid("changed order", text(bytes), "changed")
        bytes = keyBytes(personal)
        bytes[0] = UInt8(ascii: "X")
        invalid("another product", text(bytes), "otherProduct")

        let later = try LicenceIssuer(keyID: 2, privateKey: Data(repeating: 9, count: 32))
        invalid("a later key pair", try later.issue(edition: .personal, issued: issued, order: "ord-2001",
                                                    name: "Ada Lovelace", email: "ada@example.com"), "newerFormat")

        let file = File(publicKeys: ["1": issuer.publicKey.base64EncodedString()], revoked: [revokedOrder], cases: cases)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(file) + Data("\n".utf8)
    }

    // The key's bytes, from its text, for the cases that change them.
    static func keyBytes(_ key: String) -> [UInt8] {
        var base64 = key.dropFirst("SPACECOMMAND-1-".count).replacing("-", with: "+").replacing("_", with: "/")
        while base64.count % 4 != 0 { base64 += "=" }
        return Array(Data(base64Encoded: String(base64))!)
    }

    static func text(_ bytes: [UInt8]) -> String {
        "SPACECOMMAND-1-" + Data(bytes).base64EncodedString()
            .replacing("+", with: "-").replacing("/", with: "_").replacing("=", with: "")
    }

    static func hex<C: Collection<UInt8>>(_ bytes: C) -> String {
        bytes.map { String(format: "%02x", $0) }.joined()
    }
}

import Foundation
import Testing
@testable import SpaceCommandLicence

/// The shared vectors from `sc-licence vectors`, which the PHP signer's
/// tests read too.
@Suite struct VectorTests {
    struct File: Decodable {
        var publicKeys: [String: String]
        var revoked: [String]
        var cases: [Case]
    }

    struct Case: Decodable, CustomTestStringConvertible {
        struct Fields: Decodable {
            var edition: String, seats: Int, issuedDay: Int, order: String, name: String, email: String, keyID: Int
        }
        var name: String
        var input: String
        var licence: Fields?
        var signedHex: String?
        var problem: String?
        var testDescription: String { name }
    }

    static let file: File = {
        let url = Bundle.module.url(forResource: "vectors", withExtension: "json")!
        return try! JSONDecoder().decode(File.self, from: Data(contentsOf: url))
    }()

    static var reader: LicenceReader {
        LicenceReader(publicKeys: Dictionary(uniqueKeysWithValues: file.publicKeys.map { (UInt8($0)!, Data(base64Encoded: $1)!) }),
                      revoked: Set(file.revoked))
    }

    @Test(arguments: file.cases) func readsAsExpected(_ vector: Case) throws {
        let result = Self.reader.read(vector.input)
        if let expected = vector.licence {
            let licence = try result.get()
            #expect(licence.edition.name == expected.edition)
            #expect(licence.seats == expected.seats)
            #expect(licence.issued == Date(timeIntervalSince1970: TimeInterval(expected.issuedDay) * 86_400))
            #expect(licence.order == expected.order)
            #expect(licence.name == expected.name)
            #expect(licence.email == expected.email)
            #expect(Int(licence.keyID) == expected.keyID)
            let bytes = try #require(KeyFormat.bytes(base64url: licence.text.dropFirst("SPACECOMMAND-1-".count)))
            let signed = try #require(KeyFormat.decode(bytes)).signed
            #expect(signed.map { String(format: "%02x", $0) }.joined() == vector.signedHex)
        } else {
            guard case .failure(let problem) = result else { Issue.record("read, but expected \(vector.problem ?? "")"); return }
            let name = switch problem {
            case .notFound: "notFound"
            case .otherProduct: "otherProduct"
            case .changed: "changed"
            case .newerFormat: "newerFormat"
            case .revoked: "revoked"
            }
            #expect(name == vector.problem)
        }
    }

    @Test func theSignedBytesAreTheFieldsLaidOut() throws {
        let personal = try #require(Self.file.cases.first { $0.name == "personal" }?.licence)
        let fields = KeyFormat.Fields(keyID: 1, edition: Edition.personal.rawValue, seats: 1,
                                      issuedDay: UInt32(personal.issuedDay), order: personal.order,
                                      name: personal.name, email: personal.email)
        let bytes = try #require(KeyFormat.signedBytes(fields))
        #expect(bytes.map { String(format: "%02x", $0) }.joined() == Self.file.cases[0].signedHex)
    }
}

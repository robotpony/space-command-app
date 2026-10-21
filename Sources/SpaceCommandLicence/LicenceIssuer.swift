import CryptoKit
import Foundation

/// Signs keys. For `sc-licence` and the tests only: the app never links a
/// private key, and paid keys are signed on keys.space-command.ca.
public struct LicenceIssuer: Sendable {
    public enum Problem: Error, Sendable, Equatable {
        /// The private key isn't a raw 32-byte Ed25519 key.
        case badPrivateKey
        /// Order, name or email is over 255 bytes of UTF-8.
        case tooLong(String)
        /// Seats outside 1–65535.
        case seats(Int)
    }

    let keyID: UInt8
    let privateKey: Curve25519.Signing.PrivateKey

    public init(keyID: UInt8, privateKey: Data) throws(Problem) {
        guard let key = try? Curve25519.Signing.PrivateKey(rawRepresentation: privateKey) else { throw .badPrivateKey }
        self.keyID = keyID
        self.privateKey = key
    }

    /// The public half, raw, for `LicenceKeys.published`.
    public var publicKey: Data { privateKey.publicKey.rawRepresentation }

    /// A key's text, `SPACECOMMAND-1-…`. CryptoKit's signatures are
    /// randomized, so the same fields give a different, equally valid key
    /// on each call.
    public func issue(edition: Edition, seats: Int = 1, issued: Date = .now,
                      order: String, name: String, email: String) throws(Problem) -> String {
        guard (1...Int(UInt16.max)).contains(seats) else { throw .seats(seats) }
        for (field, text) in [("order", order), ("name", name), ("email", email)] where text.utf8.count > 255 {
            throw .tooLong(field)
        }
        let day = UInt32(max(0, (issued.timeIntervalSince1970 / 86_400).rounded(.down)))
        let fields = KeyFormat.Fields(keyID: keyID, edition: edition.rawValue, seats: UInt16(seats),
                                      issuedDay: day, order: order, name: name, email: email)
        guard let signed = KeyFormat.signedBytes(fields),
              let signature = try? privateKey.signature(for: KeyFormat.message(signed)) else {
            throw .tooLong("order, name or email")
        }
        return KeyFormat.text(signed + Array(signature))
    }

    /// The link form, which opens Settings › Licence with the key filled in.
    public static func link(for key: String) -> String {
        "spacecommand://licence?key=" + key
    }

    /// A new key pair, as raw 32-byte keys.
    public static func newKeyPair() -> (privateKey: Data, publicKey: Data) {
        let key = Curve25519.Signing.PrivateKey()
        return (key.rawRepresentation, key.publicKey.rawRepresentation)
    }
}

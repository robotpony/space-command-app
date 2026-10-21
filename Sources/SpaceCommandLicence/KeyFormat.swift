import Foundation

/// The key's bytes and text, format 1 (`docs/design/licensing/proposal.md`
/// › The licence key):
///
///     product "SC" · format · key ID · edition · seats (2) · issued (4, days
///     since 1970) · order · name · email · Ed25519 signature (64)
///
/// Numbers are big-endian. Order, name and email are a length byte and that
/// many UTF-8 bytes. The signature covers `space-command-licence-v1\0` and
/// every byte before it, so a signature made for anything else can't pass.
/// The text is `SPACECOMMAND-1-` and the bytes in base64url, unpadded.
enum KeyFormat {
    static let product: [UInt8] = Array("SC".utf8)
    static let version: UInt8 = 1
    static let textPrefix = "SPACECOMMAND-"
    static let signedPrefix: [UInt8] = Array("space-command-licence-v1".utf8) + [0]
    static let signatureLength = 64

    /// The fields a key carries, before it's signed.
    struct Fields: Equatable {
        var keyID: UInt8
        var edition: UInt8
        var seats: UInt16
        var issuedDay: UInt32
        var order: String
        var name: String
        var email: String
    }

    /// A key's bytes, split into what's signed and the signature.
    struct Decoded {
        var fields: Fields
        var signed: [UInt8]
        var signature: [UInt8]
    }

    /// The bytes a signature is made over, or nil when a text field is over
    /// 255 bytes.
    static func signedBytes(_ fields: Fields) -> [UInt8]? {
        var bytes = product + [version, fields.keyID, fields.edition]
        bytes += [UInt8(fields.seats >> 8), UInt8(fields.seats & 0xFF)]
        bytes += (0..<4).reversed().map { UInt8((fields.issuedDay >> ($0 * 8)) & 0xFF) }
        for text in [fields.order, fields.name, fields.email] {
            let utf8 = Array(text.utf8)
            guard utf8.count <= 255 else { return nil }
            bytes += [UInt8(utf8.count)] + utf8
        }
        return bytes
    }

    /// What the signature is checked against: the domain prefix, then the fields.
    static func message(_ signed: [UInt8]) -> Data {
        Data(signedPrefix + signed)
    }

    static func text(_ bytes: [UInt8]) -> String {
        textPrefix + "\(version)-" + base64url(bytes)
    }

    // MARK: Reading

    /// Splits a key's bytes into its fields, taking only as many bytes as the
    /// lengths inside say, so anything after the key is ignored. Nil when the
    /// bytes run out first.
    static func decode(_ bytes: [UInt8]) -> Decoded? {
        var cursor = 0
        func take(_ count: Int) -> ArraySlice<UInt8>? {
            guard cursor + count <= bytes.count else { return nil }
            defer { cursor += count }
            return bytes[cursor..<cursor + count]
        }
        func text() -> String? {
            guard let length = take(1)?.first, let utf8 = take(Int(length)) else { return nil }
            return String(validating: utf8, as: UTF8.self)
        }
        guard let head = take(11) else { return nil }
        let h = Array(head)
        let seats = UInt16(h[5]) << 8 | UInt16(h[6])
        let day = h[7...10].reduce(UInt32(0)) { $0 << 8 | UInt32($1) }
        guard let order = text(), let name = text(), let email = text() else { return nil }
        let signedEnd = cursor
        guard let signature = take(signatureLength) else { return nil }
        let fields = Fields(keyID: h[3], edition: h[4], seats: seats, issuedDay: day,
                            order: order, name: name, email: email)
        return Decoded(fields: fields, signed: Array(bytes[0..<signedEnd]), signature: Array(signature))
    }

    static let base64urlAlphabet = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_")

    static func base64url(_ bytes: [UInt8]) -> String {
        Data(bytes).base64EncodedString()
            .replacing("+", with: "-")
            .replacing("/", with: "_")
            .replacing("=", with: "")
    }

    /// Decodes base64url, padding a short last group with zero bits, so text
    /// run on after the key (a word the wrapping joined to it) only adds bytes
    /// past the key's end, where `decode` doesn't look.
    static func bytes(base64url text: Substring) -> [UInt8]? {
        var standard = String(text).replacing("-", with: "+").replacing("_", with: "/")
        if standard.count % 4 == 1 { standard.removeLast() }
        while standard.count % 4 != 0 { standard += "A" }
        return Data(base64Encoded: standard).map(Array.init)
    }
}

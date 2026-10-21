import CryptoKit
import Foundation

/// Finds a key in whatever was pasted or clicked and checks it, offline.
public struct LicenceReader: Sendable {
    let publicKeys: [UInt8: Curve25519.Signing.PublicKey]
    let revoked: Set<String>

    /// `publicKeys` maps each key ID to its raw 32-byte Ed25519 public key;
    /// one that isn't 32 bytes is left out. `revoked` holds order IDs.
    public init(publicKeys: [UInt8: Data], revoked: Set<String>) {
        self.publicKeys = publicKeys.compactMapValues { try? Curve25519.Signing.PublicKey(rawRepresentation: $0) }
        self.revoked = revoked
    }

    /// Reads a bare key, a `spacecommand://licence?key=` link, or a whole
    /// pasted email. Spaces and line breaks are ignored, since mail clients
    /// wrap long lines, and the key is found wherever it sits.
    public func read(_ text: String) -> Result<Licence, LicenceProblem> {
        let joined = String(text.unicodeScalars.filter { !CharacterSet.whitespacesAndNewlines.contains($0) })
        guard let prefix = joined.range(of: KeyFormat.textPrefix) else { return .failure(.notFound) }

        // The format number, then a dash, then the bytes.
        let rest = joined[prefix.upperBound...]
        let digits = rest.prefix { $0.isASCII && $0.isNumber }
        guard let format = Int(digits), rest.dropFirst(digits.count).first == "-" else { return .failure(.changed) }
        guard format == Int(KeyFormat.version) else {
            return .failure(format > Int(KeyFormat.version) ? .newerFormat(format) : .changed)
        }
        let encoded = rest.dropFirst(digits.count + 1).prefix { KeyFormat.base64urlAlphabet.contains($0) }
        guard let bytes = KeyFormat.bytes(base64url: encoded),
              bytes.count >= 2 else { return .failure(.changed) }
        guard Array(bytes.prefix(2)) == KeyFormat.product else { return .failure(.otherProduct) }
        guard bytes.count > 2, bytes[2] == KeyFormat.version,
              let decoded = KeyFormat.decode(bytes) else { return .failure(.changed) }

        let fields = decoded.fields
        guard let publicKey = publicKeys[fields.keyID] else {
            // A later key pair than this build ships means a newer app; an
            // earlier one that's gone was retired, as a leaked key would be.
            let newest = publicKeys.keys.max() ?? 0
            return .failure(fields.keyID > newest ? .newerFormat(format) : .revoked)
        }
        guard publicKey.isValidSignature(decoded.signature, for: KeyFormat.message(decoded.signed)) else {
            return .failure(.changed)
        }
        // Signed by us, so an edition this build doesn't know is from a newer one.
        guard let edition = Edition(rawValue: fields.edition) else { return .failure(.newerFormat(format)) }
        guard !revoked.contains(fields.order) else { return .failure(.revoked) }

        return .success(Licence(
            edition: edition,
            seats: Int(fields.seats),
            issued: Date(timeIntervalSince1970: TimeInterval(fields.issuedDay) * 86_400),
            order: fields.order,
            name: fields.name,
            email: fields.email,
            text: KeyFormat.text(decoded.signed + decoded.signature),
            keyID: fields.keyID))
    }
}

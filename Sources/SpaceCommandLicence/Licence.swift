import Foundation

/// What a key was sold or given as. The raw value is the key's edition byte.
public enum Edition: UInt8, Sendable, CaseIterable {
    case personal = 1, team, beta, comp

    /// The name `sc-licence issue --edition` takes.
    public var name: String {
        switch self {
        case .personal: "personal"
        case .team: "team"
        case .beta: "beta"
        case .comp: "comp"
        }
    }

    public init?(name: String) {
        guard let edition = Self.allCases.first(where: { $0.name == name.lowercased() }) else { return nil }
        self = edition
    }
}

/// A key that checked out: signed by a key pair the app knows, for this
/// product, and not revoked.
public struct Licence: Sendable, Equatable {
    public let edition: Edition
    public let seats: Int
    public let issued: Date
    public let order: String
    public let name: String
    public let email: String
    /// The key as written, for Copy Key: only the key, whatever it was found in.
    public let text: String
    /// The key pair that signed it.
    public let keyID: UInt8
}

/// Why a key didn't check out, one case per message in Settings › Licence
/// (`docs/design/licensing/proposal.md` › The licence key).
public enum LicenceProblem: Error, Sendable, Equatable {
    /// No `SPACECOMMAND-` text anywhere in what was pasted.
    case notFound
    /// A key in this format, but for another app.
    case otherProduct
    /// Cut short, or a byte changed since it was signed.
    case changed
    /// Made for a newer app: a newer format, edition, or key pair than this
    /// build knows. Updating is the way out.
    case newerFormat(Int)
    /// Refunded or shared, or signed by a retired key pair.
    case revoked
}

import Foundation

/// What each release checks keys against, compiled in.
public enum LicenceKeys {
    /// Each key pair's raw Ed25519 public key, by key ID. `sc-licence keygen`
    /// prints the line to add here. Removing a pair's line retires every key
    /// it signed, at the release that removes it.
    public static let published: [UInt8: Data] = [
        1: Data(base64Encoded: "vIJu7LM8h8WG8jPmTqL7Uv6pkhBe3zpQNDkYP68DtMw=")!,
    ]

    /// Order IDs of refunded or shared keys. A revoked key stops working at
    /// the next release, never sooner, and the app never asks a server.
    public static let revoked: Set<String> = []

    /// A reader for this release's keys and revoked list.
    public static var reader: LicenceReader {
        LicenceReader(publicKeys: published, revoked: revoked)
    }
}

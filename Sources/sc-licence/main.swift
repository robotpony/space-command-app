// sc-licence: makes the licence key pair, and issues and checks keys by hand
// (comp and beta keys, and keys for testing). Paid keys are signed on
// keys.space-command.ca. See docs/design/licensing/proposal.md.
//
//   swift run sc-licence keygen [--id 1]
//   swift run sc-licence export [--id 1]
//   swift run sc-licence issue --edition beta --name "Ada Lovelace" --email ada@example.com
//   swift run sc-licence check "SPACECOMMAND-1-…"
//   swift run sc-licence vectors
//
// The private key lives in the login Keychain, never in git or a file.

import Foundation
import Security
import SpaceCommandLicence

let usage = """
usage: sc-licence keygen [--id <n>]
       sc-licence export [--id <n>]
       sc-licence issue --edition personal|team|beta|comp --name <name> --email <email>
                        [--seats <n>] [--order <id>] [--id <n>]
       sc-licence check <key, link or pasted email>
       sc-licence vectors [<out.json>]

"""

func fail(_ message: String, code: Int32 = 1) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(code)
}

var arguments = Array(CommandLine.arguments.dropFirst())
guard !arguments.isEmpty else { fail(usage, code: 2) }
let command = arguments.removeFirst()

/// Takes `--flag value` out of the arguments.
@MainActor func option(_ flag: String) -> String? {
    guard let index = arguments.firstIndex(of: flag) else { return nil }
    guard index + 1 < arguments.count else { fail("\(flag) needs a value", code: 2) }
    defer { arguments.removeSubrange(index...(index + 1)) }
    return arguments[index + 1]
}

@MainActor func keyID() -> UInt8 {
    guard let text = option("--id") else { return 1 }
    guard let id = UInt8(text), id > 0 else { fail("--id is a number from 1 to 255", code: 2) }
    return id
}

// MARK: The Keychain

/// The login Keychain item holding key pair `id`'s raw private key.
enum Keychain {
    static let service = "ca.space-command.licence"

    static func query(_ id: UInt8) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: "key-\(id)"]
    }

    static func privateKey(_ id: UInt8) -> Data? {
        var query = query(id)
        query[kSecReturnData as String] = true
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? Data
    }

    static func save(_ key: Data, id: UInt8) {
        var item = query(id)
        item[kSecValueData as String] = key
        item[kSecAttrLabel as String] = "Space Command licence signing key \(id)"
        let status = SecItemAdd(item as CFDictionary, nil)
        guard status == errSecSuccess else {
            fail("Couldn't save the key in the Keychain (\(status)): \(SecCopyErrorMessageString(status, nil) as String? ?? "")")
        }
    }
}

// MARK: Commands

func swiftLine(_ id: UInt8, _ publicKey: Data) -> String {
    "\(id): Data(base64Encoded: \"\(publicKey.base64EncodedString())\")!,"
}

func describe(_ licence: Licence) -> String {
    """
    Edition  \(licence.edition.name)
    Seats    \(licence.seats)
    Issued   \(licence.issued.formatted(.iso8601.year().month().day()))
    Order    \(licence.order)
    Name     \(licence.name)
    Email    \(licence.email)
    Key pair \(licence.keyID)
    """
}

func describe(_ problem: LicenceProblem) -> String {
    switch problem {
    case .notFound: "No key found: a key starts with SPACECOMMAND-1-."
    case .otherProduct: "A key for another app."
    case .changed: "Changed since it was made, or cut short: the signature doesn't check out."
    case .newerFormat(let format): "For a newer Space Command (format \(format), or a key pair this build doesn't ship)."
    case .revoked: "Revoked: its order is on the revoked list, or its key pair was retired."
    }
}

switch command {
case "keygen":
    let id = keyID()
    guard Keychain.privateKey(id) == nil else {
        fail("Key pair \(id) is already in the Keychain. Pick another --id, or remove the item \"\(Keychain.service)\" / key-\(id) first.")
    }
    let pair = LicenceIssuer.newKeyPair()
    Keychain.save(pair.privateKey, id: id)
    print("""
    Made key pair \(id). Its private key is in the login Keychain (service \(Keychain.service), account key-\(id)).

    Add this line to LicenceKeys.published in Sources/SpaceCommandLicence/LicenceKeys.swift:

        \(swiftLine(id, pair.publicKey))

    Back up the private key (sc-licence export --id \(id) prints it), and give the
    signer on keys.space-command.ca the same one when selling starts.
    """)

case "export":
    let id = keyID()
    guard let privateKey = Keychain.privateKey(id) else { fail("No key pair \(id) in the Keychain.") }
    FileHandle.standardError.write(Data("Key pair \(id)'s private key, base64. Anyone holding it can sign keys: keep it out of git, chat and email.\n".utf8))
    print(privateKey.base64EncodedString())

case "issue":
    let id = keyID()
    guard let editionName = option("--edition") else { fail("issue needs --edition", code: 2) }
    guard let edition = Edition(name: editionName) else { fail("Unknown edition \(editionName): personal, team, beta or comp", code: 2) }
    guard let name = option("--name"), let email = option("--email") else { fail("issue needs --name and --email", code: 2) }
    let seatsText = option("--seats") ?? "1"
    guard let seats = Int(seatsText) else { fail("--seats is a number", code: 2) }
    let day = Date.now.formatted(.iso8601.year().month().day().dateSeparator(.omitted))
    let order = option("--order") ?? "\(edition.name)-\(day)-\(String(UInt16.random(in: .min ... .max), radix: 16))"
    guard let privateKey = Keychain.privateKey(id) else { fail("No key pair \(id) in the Keychain. Run sc-licence keygen first.") }
    do {
        let key = try LicenceIssuer(keyID: id, privateKey: privateKey)
            .issue(edition: edition, seats: seats, order: order, name: name, email: email)
        print(key)
        print(LicenceIssuer.link(for: key))
        FileHandle.standardError.write(Data("Order \(order). Keep it: revoking this key takes its order ID.\n".utf8))
    } catch {
        fail("Couldn't issue the key: \(error)")
    }

case "check":
    let text = arguments.isEmpty
        ? String(decoding: FileHandle.standardInput.readDataToEndOfFile(), as: UTF8.self)
        : arguments.joined(separator: " ")
    // The release's keys, plus any pair in this Keychain, so keys can be
    // checked before the public key ships.
    var publicKeys = LicenceKeys.published
    for id in UInt8(1)...8 where publicKeys[id] == nil {
        if let key = Keychain.privateKey(id), let issuer = try? LicenceIssuer(keyID: id, privateKey: key) {
            publicKeys[id] = issuer.publicKey
        }
    }
    switch LicenceReader(publicKeys: publicKeys, revoked: LicenceKeys.revoked).read(text) {
    case .success(let licence): print(describe(licence))
    case .failure(let problem): fail(describe(problem))
    }

case "vectors":
    let out = arguments.first ?? "Tests/SpaceCommandLicenceTests/vectors.json"
    do {
        try LicenceVectors.make().write(to: URL(filePath: out))
        print("Wrote \(out)")
    } catch {
        fail("Couldn't write \(out): \(error)")
    }

default:
    fail(usage, code: 2)
}

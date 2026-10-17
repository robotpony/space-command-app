import Foundation
import Testing
@testable import SpaceCommandCore

/// Fixture files end in `.fixture`, so the app doesn't read them as tasks
/// when it scans this repo.
enum Fixture {
    static func text(_ name: String) throws -> String {
        let url = try #require(Bundle.module.url(forResource: name, withExtension: "fixture", subdirectory: "Fixtures"))
        return try String(contentsOf: url, encoding: .utf8)
    }
}

/// Lines joined with `\n` and a trailing newline.
func doc(_ lines: String...) -> String {
    lines.joined(separator: "\n") + "\n"
}

func parse(_ text: String, path: String = "note.md", formats: [TaskFormat] = []) -> [Item] {
    DocumentParser.parse(text, path: path, formats: formats).items
}

extension Item {
    var summary: String { displayText }
}

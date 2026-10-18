import Foundation


/// A `.gitmodules` file, as far as Settings › Folders needs it: where each
/// submodule sits, for the "Ignore" suggestion.
public enum GitModules {
    /// Each submodule's `path`, relative to the file's folder, in file order.
    public static func paths(in text: String) -> [String] {
        TextLines(text).contents.compactMap { raw in
            let line = raw.trimmingWhitespace()
            guard !line.hasPrefix("#"), !line.hasPrefix(";"), let equals = line.firstIndex(of: "="),
                  line[..<equals].trimmingWhitespace() == "path" else { return nil }
            let path = line[line.index(after: equals)...].trimmingWhitespace()
                .trimmingCharacters(in: CharacterSet(charactersIn: "\""))
            return path.isEmpty ? nil : path
        }
    }
}

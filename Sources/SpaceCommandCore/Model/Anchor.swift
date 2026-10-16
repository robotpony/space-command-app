/// How the app finds an item again. Plain text has no IDs, so an item is
/// known by its file, its normalized text, the heading above it, and a hash
/// of the lines around it. App-side state (overrides, UI state) is keyed by
/// anchors, and every write locates its target through one.
public struct Anchor: Hashable, Sendable, Codable {
    public var path: String
    /// The item's text without markers, state tags or stamps.
    public var text: String
    /// The section label above the item, if any.
    public var heading: String?
    /// A stable hash of the nearest non-blank lines before and after.
    public var neighbours: UInt64

    public init(path: String, text: String, heading: String?, neighbours: UInt64) {
        self.path = path
        self.text = text
        self.heading = heading
        self.neighbours = neighbours
    }

    /// Builds the anchor for the line at `index`.
    static func make(path: String, document: MarkdownDocument, index: Int, heading: String?) -> Anchor {
        Anchor(path: path,
               text: ItemText.normalized(document[index]),
               heading: heading,
               neighbours: neighbourHash(document, index))
    }

    static func neighbourHash(_ document: MarkdownDocument, _ index: Int) -> UInt64 {
        func nearest(_ indices: some Sequence<Int>) -> String {
            for candidate in indices where !document[candidate].isBlank {
                return ItemText.normalized(document[candidate])
            }
            return ""
        }
        let before = nearest(stride(from: index - 1, through: 0, by: -1))
        let after = nearest((index + 1)..<document.count)
        return StableHash.fnv1a(before + "\n" + after)
    }
}

/// FNV-1a, 64-bit. Swift's `Hasher` is seeded per process, and anchors are
/// stored, so they need a hash that's the same on every run.
enum StableHash {
    static func fnv1a(_ string: String) -> UInt64 {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in string.utf8 {
            hash ^= UInt64(byte)
            hash &*= 0x100000001b3
        }
        return hash
    }
}

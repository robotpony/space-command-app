import SpaceCommandCore

/// Undo for a file edited since our write: put back only the lines we
/// changed, if they're still there as we wrote them.
///
/// The hunk is what differs between the original and what we wrote, found
/// by trimming the lines they share at each end. It's located in the
/// current text by its own lines plus one line of context on each side,
/// and must match exactly once. Anything less certain is a refusal.
enum UndoHunk {
    static func reverse(original: String, written: String, current: String) -> String? {
        let old = TextLines(original).contents
        let new = TextLines(written).contents
        var lines = TextLines(current)
        let now = lines.contents

        var prefix = 0
        while prefix < old.count, prefix < new.count, old[prefix] == new[prefix] { prefix += 1 }
        var suffix = 0
        while suffix < old.count - prefix, suffix < new.count - prefix,
              old[old.count - 1 - suffix] == new[new.count - 1 - suffix] { suffix += 1 }

        let oldHunk = Array(old[prefix..<(old.count - suffix)])
        let newHunk = Array(new[prefix..<(new.count - suffix)])
        guard !oldHunk.isEmpty || !newHunk.isEmpty else { return nil }

        let before = prefix > 0 ? [new[prefix - 1]] : []
        let after = suffix > 0 ? [new[new.count - suffix]] : []
        let pattern = before + newHunk + after
        guard pattern.count <= now.count else { return nil }

        let starts = (0...(now.count - pattern.count)).filter { start in
            if before.isEmpty, start != 0 { return false }
            if after.isEmpty, start + pattern.count != now.count { return false }
            return Array(now[start..<(start + pattern.count)]) == pattern
        }
        guard starts.count == 1, let start = starts.first.map({ $0 + before.count }) else { return nil }
        lines.replace(start..<(start + newHunk.count), with: oldHunk)
        return lines.text
    }
}

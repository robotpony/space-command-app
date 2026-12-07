/// A change to one item, as text in and text out.
public enum Mutation: Equatable, Sendable {
    /// Done, in the form the item already uses: `[x]` on a checkbox,
    /// `#todo` to `#todone` on a tagged line (both on a tagged checkbox), a
    /// strike-through on an idea without a box (Let Go), and a block moved
    /// to the closed section in a header report. No date is stamped
    /// (decided 2026-10-16: warped-command's `@date` was an Obsidian-era
    /// necessity, and done items are decorated by the app, not by `~~`).
    case complete
    /// Done in a post: a task kept in an HTML comment there is taken out,
    /// and its comment with it when nothing else is left in it; any other
    /// is done as `complete` does (`CommentTask`).
    case completeInPost
    /// The reverse of `complete`.
    case reopen
    /// Sets the priority tag, or clears it with `nil`. An existing tag is
    /// replaced where it stands; a new one goes at the end of the line.
    case setPriority(Priority?)
    /// Snoozes until the start of a day, `#snooze/2026-12-20`, or with nil
    /// until it's taken off, a bare `#snooze`. A snooze tag already on the
    /// line, dated or not, an alias included, is replaced where it stands;
    /// otherwise the tag goes at the end of the line.
    case snooze(until: SnoozeDay?)
    /// Removes the line's snooze, its date included, and its read-alikes
    /// (`#snoozed`, `#future`): you changed your mind, so there's no snooze
    /// to record.
    case unsnooze
    case focus
    case unfocus
    /// An idea becomes a task in place: `#idea` to `#todo`.
    case makeTask
    /// A test file's box, to one of its three states: pass is `[x]`, fail
    /// an open box with `#fail` (an existing `[!]` is left as it is), not
    /// run an open box. Each drops the `#fail` it no longer needs.
    case setTest(TestState)
    /// A triage line's record, in place of the one it had: "→ Phase 25",
    /// "→ Future" or struck through; nil takes it off (`TriageRecord`).
    case setTriage(TriageRecord?)
}

/// Why a write didn't happen. Each case is said on the row.
public enum Refusal: Error, Equatable, Sendable {
    /// "No longer in TODO.md. Nothing was changed."
    case missing(path: String)
    /// Several lines match; the user picks one.
    case ambiguous([Candidate])
    /// The change doesn't apply to this item as it now stands.
    case notApplicable(String)
}

/// A successful change.
public struct Edit: Equatable, Sendable {
    /// The whole new text of the file.
    public var text: String
    /// Zero-based line of the item after the change.
    public var line: Int
}

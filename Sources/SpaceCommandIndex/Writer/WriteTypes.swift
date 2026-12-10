import Foundation
import SpaceCommandCore

/// One change to one file, as the app asks for it. Several changes make
/// one undoable step: moving focus is an unfocus and a focus, perhaps in
/// two files, written together or not at all.
public struct FileChange: Sendable {
    public enum Kind: Sendable {
        /// A mutation on the item the anchor finds (re-located, never by line).
        case item(Anchor, Mutation)
        /// A mutation on the item the user picked from several candidates.
        /// With `text` (the item's anchor text), refused unless the item on
        /// that line still has it, since the file may have moved since.
        case itemOnLine(Int, Mutation, text: String? = nil)
        /// Sets a front-matter key (`reviewed:`), adding it if it's missing.
        case setFrontMatter(key: String, value: String)
        case publish
        case unpublish
        /// Any other text in, text out change (a root's `ignore` array).
        case edit(@Sendable (String) -> Result<String, Refusal>)
        /// A new file. Never overwrites; missing folders are made.
        case create(String)
        /// A new file of any bytes (an image Save to Post writes). Never
        /// overwrites; missing folders are made.
        case createData(Data)
        /// The file goes, as part of a move (Make It a Folder Post); undo
        /// puts it back as it was, if nothing has taken its place.
        case remove
    }

    public var file: RootPath
    public var kind: Kind

    public init(_ file: RootPath, _ kind: Kind) {
        self.file = file
        self.kind = kind
    }

    /// A mutation on an indexed item.
    public static func item(_ item: Item, in root: RootID, _ mutation: Mutation) -> FileChange {
        FileChange(RootPath(root: root, path: item.path), .item(item.anchor, mutation))
    }
}

/// Why nothing was written. The app says it on the row; the file is untouched.
public enum WriteRefusal: Error, Equatable, Sendable {
    /// The file, or the item in it, is gone: "No longer in TODO.md."
    case missing(RootPath)
    /// Several lines match; the user picks one (`FileChange.Kind.itemOnLine`).
    case ambiguous(RootPath, [Candidate])
    /// The change doesn't apply to the item as it now stands.
    case notApplicable(RootPath, String)
    /// A cloud placeholder: writing would download it first.
    case evicted(RootPath)
    /// Not text, or text that can't be written back without changing other bytes.
    case unreadable(RootPath)
    /// A new file would overwrite one.
    case exists(RootPath)
    /// Another app kept writing the file while we tried.
    case changedDuringWrite(RootPath)
    /// Undo: the lines we wrote have been edited since, so putting the old
    /// ones back would lose that edit.
    case changedSince(RootPath)
    case rootUnavailable(RootID)
    /// A change to several files failed part way, and these couldn't be
    /// put back (another app saved them meanwhile). They're listed in
    /// `interruptedWrites` for Keep File or Restore Original.
    case interrupted([RootPath])
    case nothingToUndo
    /// The app isn't writing at all (a beta without its key, or one that's
    /// ended), with what to say: "This beta has ended. Update to make changes."
    case readOnly(String)
    /// Disk or database trouble, with the file being saved when it was a
    /// write that failed.
    case failed(String, file: RootPath? = nil)
}

public struct WriteReceipt: Equatable, Sendable {
    /// The journal's change number, for undo.
    public var change: Int64
    public var label: String
    public var files: [WrittenFile]
}

public struct WrittenFile: Equatable, Sendable {
    public var file: RootPath
    /// Each item change's line afterwards, zero-based, in request order.
    public var lines: [Int]
    /// The file was edited after it was indexed; the item was found by its anchor.
    public var changedSinceIndexed: Bool
}

/// A change ⌘Z can take back.
public struct UndoableChange: Equatable, Sendable {
    public var change: Int64
    /// "Complete", "Move Focus": the app shows "Undo Complete".
    public var label: String
    public var files: [RootPath]
    public var at: Date
}

/// A write a crash left half done, found at launch. The user chooses Keep
/// File or Restore Original.
public struct InterruptedWrite: Equatable, Sendable {
    public var id: Int64
    public var file: RootPath
    public var label: String
    public var at: Date
}

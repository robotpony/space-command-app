/// Space Command's pure core: parsers, mutations, the model and anchors.
/// No file or network I/O happens here; the index reads, the writer writes.
public enum SpaceCommandCore {
    /// Kept in step with the top entry of `CHANGELOG.md` and `MARKETING_VERSION` in `project.yml`.
    public static let version = "0.173.15"
}

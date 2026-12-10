/// Words for `/bin/sh -c`, for values the app adds to a command (a site's
/// path, a config file's name), so a value is never read as shell syntax.
public enum Shell {
    private static let literal = Set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_@%+=:,./-")

    /// `text` as one shell word: as it is when the shell reads every
    /// character literally, else single-quoted.
    public static func quoted(_ text: String) -> String {
        if !text.isEmpty, text.allSatisfy(literal.contains) { return text }
        return "'" + text.replacingOccurrences(of: "'", with: #"'\''"#) + "'"
    }
}

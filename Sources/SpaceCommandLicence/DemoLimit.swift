/// The demo follows five projects (`docs/design/licensing/proposal.md` › The demo).
public struct DemoLimit: Sendable {
    public static let projects = 5

    /// The projects the demo follows: the user's picks first, then the most
    /// active, up to five. Picks no longer among the projects are dropped.
    ///
    /// To keep the five steady as activity shifts, the app saves what this
    /// returns and passes it back as `picked`; activity only fills a gap.
    public static func followed(byActivity: [String], picked: [String]) -> [String] {
        let known = Set(byActivity)
        var followed: [String] = []
        for project in picked + byActivity where known.contains(project) && !followed.contains(project) {
            followed.append(project)
            if followed.count == projects { break }
        }
        return followed
    }
}

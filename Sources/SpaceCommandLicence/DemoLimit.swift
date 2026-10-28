/// The demo follows one project (`docs/design/licensing/proposal.md` › The demo).
public struct DemoLimit: Sendable {
    public static let projects = 1

    /// The projects the demo follows: the user's pick first, then the most
    /// active, up to `projects`. Picks no longer among the projects are dropped.
    ///
    /// To keep the choice steady as activity shifts, the app saves what this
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

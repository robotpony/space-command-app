import Foundation
import Testing
@testable import SpaceCommandIndex
import SpaceCommandCore

@Suite struct HealthTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let day: TimeInterval = 86_400

    func project(_ signals: Set<Project.Signal> = [.git], commit: Date? = nil) -> ProjectInfo {
        ProjectInfo(ref: RootPath(root: "r", path: "app"), project: Project(name: "app", path: "app", signals: signals),
                    lastCommit: commit)
    }

    func file(_ path: String, daysAgo: Double, reviewed: String? = nil) -> FileRecord {
        FileRecord(rootID: "r", path: path, inode: 0, mtime: now.timeIntervalSince1970 - daysAgo * day, size: 0, hash: nil,
                   evicted: false, shape: nil, reviewedKey: reviewed == nil ? nil : "reviewed", reviewedDay: reviewed,
                   declaresProject: false, plan: nil)
    }

    func evaluate(_ project: ProjectInfo, files: [FileRecord], markers: [String] = ["README.md", "LICENSE", "CHANGELOG.md", "CLAUDE.md"],
                  driftDoc: String? = nil, hidden: Set<String> = [], settings: IndexSettings = IndexSettings()) -> ProjectHealth {
        HealthCheck.evaluate(project: project, folder: FolderRecord(rootID: "r", path: "app", markers: markers, chapterFiles: 0),
                             files: files, driftDoc: driftDoc, hidden: hidden, settings: settings, now: now)
    }

    @Test func recencyUsesTheLatestOfCommitAndFileChange() {
        let health = evaluate(project(commit: now.addingTimeInterval(-40 * day)), files: [file("app/a.md", daysAgo: 10)])
        #expect(health.lastActivity == now.addingTimeInterval(-10 * day))
        #expect(health.signals == [.recency(lastActivity: now.addingTimeInterval(-10 * day), stale: false)])
    }

    @Test func weeksCountCommitsAndFileChangesOldestFirst() {
        var app = project(commit: now.addingTimeInterval(-day))
        app.commits = [now.addingTimeInterval(-day), now.addingTimeInterval(-2 * day), now.addingTimeInterval(-20 * day),
                       now.addingTimeInterval(-90 * day)]
        let health = evaluate(app, files: [file("app/a.md", daysAgo: 3), file("app/b.md", daysAgo: 50)])
        #expect(health.weeks == [1, 0, 0, 0, 0, 1, 0, 3])
        #expect(health.recentActivity == 4)
    }

    @Test func staleAfterTheThreshold() {
        let quiet = evaluate(project(commit: now.addingTimeInterval(-31 * day)), files: [])
        #expect(quiet.signals == [.recency(lastActivity: now.addingTimeInterval(-31 * day), stale: true)])
        let patient = evaluate(project(commit: now.addingTimeInterval(-31 * day)), files: [],
                               settings: IndexSettings(staleDays: 60))
        #expect(patient.signals.first?.tone == .healthy)
    }

    @Test func driftChecksRootLevelDocs() throws {
        let reviewedDay = "2026-06-01"
        let reviewed = try #require(HealthCheck.date(reviewedDay))
        let busy = Date(timeIntervalSince1970: reviewed.timeIntervalSince1970 + 45 * day)
        let files = [
            file("app/README.md", daysAgo: 400, reviewed: reviewedDay),
            file("app/content/post.md", daysAgo: 400, reviewed: reviewedDay),
        ]
        let health = HealthCheck.evaluate(project: project(commit: busy), folder: nil, files: files, driftDoc: nil,
                                          hidden: ["missingSetup"], settings: IndexSettings(), now: busy)
        #expect(health.signals.contains(.docDrift(doc: "app/README.md", reviewed: reviewed, lastActivity: busy)))
        #expect(!health.signals.contains { if case .docDrift(let doc, _, _) = $0 { doc == "app/content/post.md" } else { false } })

        let chosen = HealthCheck.evaluate(project: project(commit: busy), folder: nil, files: files,
                                          driftDoc: "app/content/post.md", hidden: [], settings: IndexSettings(), now: busy)
        #expect(chosen.signals.contains(.docDrift(doc: "app/content/post.md", reviewed: reviewed, lastActivity: busy)))
        #expect(!chosen.signals.contains(.docDrift(doc: "app/README.md", reviewed: reviewed, lastActivity: busy)))
    }

    @Test func missingSetupOnGitProjectsOnly() {
        let repo = evaluate(project(commit: now), files: [], markers: ["README.md"])
        #expect(repo.signals.contains(.missingSetup(files: ["LICENSE", "CHANGELOG", "CLAUDE"])))
        let book = evaluate(project([.promoted]), files: [file("app/ch1.md", daysAgo: 1)], markers: [])
        #expect(!book.signals.contains { $0.tone == .suggestion })
    }

    @Test func hiddenChecksStayHidden() {
        let health = evaluate(project(commit: now), files: [], markers: [], hidden: ["recency", "missingSetup"])
        #expect(health.signals.isEmpty)
    }
}

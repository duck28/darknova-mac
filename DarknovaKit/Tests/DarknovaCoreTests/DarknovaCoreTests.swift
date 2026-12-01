import XCTest
@testable import DarknovaCore

final class DarknovaCoreTests: XCTestCase {
    func testGraphLayoutMergeAndWip() {
        let c1 = CommitInfo(sha: "c1", shortSha: "c1", parents: [], authorName: "A", authorEmail: "a@x", authorTimestamp: 1, committerName: "A", committerEmail: "a@x", committerTimestamp: 1, subject: "root", body: "", refs: [], gpgStatus: "N", gpgSigner: "")
        let c2 = CommitInfo(sha: "c2", shortSha: "c2", parents: ["c1"], authorName: "A", authorEmail: "a@x", authorTimestamp: 2, committerName: "A", committerEmail: "a@x", committerTimestamp: 2, subject: "feat", body: "", refs: [], gpgStatus: "N", gpgSigner: "")
        let c3 = CommitInfo(sha: "c3", shortSha: "c3", parents: ["c1"], authorName: "A", authorEmail: "a@x", authorTimestamp: 3, committerName: "A", committerEmail: "a@x", committerTimestamp: 3, subject: "main", body: "", refs: [], gpgStatus: "N", gpgSigner: "")
        let c4 = CommitInfo(sha: "c4", shortSha: "c4", parents: ["c3", "c2"], authorName: "A", authorEmail: "a@x", authorTimestamp: 4, committerName: "A", committerEmail: "a@x", committerTimestamp: 4, subject: "merge", body: "", refs: [], gpgStatus: "N", gpgSigner: "")

        let res = computeCommitGraphLayout(commits: [c4, c3, c2, c1], hasWip: true, headSha: "c4")
        XCTAssertEqual(res.rows.count, 5)
        XCTAssertTrue(res.rows[0].isWip)
        XCTAssertGreaterThanOrEqual(res.maxLanes, 2)
    }

    func testConflictBlockParser() {
        let raw = "top\n<<<<<<< HEAD\nours\n=======\ntheirs\n>>>>>>> feat\nbottom\n"
        let blocks = GitService.parseConflictBlocks(content: raw)
        XCTAssertEqual(blocks.count, 1)
        XCTAssertEqual(blocks[0].oursLines, ["ours"])
        XCTAssertEqual(blocks[0].theirsLines, ["theirs"])
    }

    func testDiscoverGitReposRecursive() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("dn-mac-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let r1 = root.appendingPathComponent("alpha").path
        let r2 = root.appendingPathComponent("group/beta").path
        let ignored = root.appendingPathComponent("node_modules/skip").path
        _ = try await GitRunner.initRepo(path: r1, initialBranch: "main")
        _ = try await GitRunner.initRepo(path: r2, initialBranch: "develop")
        _ = try await GitRunner.initRepo(path: ignored, initialBranch: "main")

        let found = try await GitRunner.discoverGitRepos(rootPath: root.path, maxDepth: 5)
        XCTAssertEqual(found.map(\.name), ["alpha", "beta"])
    }

    func testLegacyThemeNamesDecodeToDark() throws {
        let json = Data(#"["midnight", "high-contrast", "light", "system", "dark", "unknown"]"#.utf8)
        let decoded = try JSONDecoder().decode([ThemeName].self, from: json)
        XCTAssertEqual(decoded, [.dark, .dark, .light, .system, .dark, .dark])
    }

    func testLegacyConfigIsCopiedNotMoved() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("dn-mac-test-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: root) }

        let oldest = root.appendingPathComponent("OpenKraken", isDirectory: true)
        let older = root.appendingPathComponent("Tako", isDirectory: true)
        let current = root.appendingPathComponent("Darknova", isDirectory: true)
        for dir in [oldest, older, current] {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        try Data("openkraken".utf8).write(to: oldest.appendingPathComponent("config.json"))
        try Data("tako".utf8).write(to: older.appendingPathComponent("config.json"))

        let target = current.appendingPathComponent("config.json")
        ConfigStore.migrateLegacyConfig(to: target, appSupport: root)

        XCTAssertEqual(try String(contentsOf: target, encoding: .utf8), "tako")
        XCTAssertTrue(fm.fileExists(atPath: older.appendingPathComponent("config.json").path))

        // An existing settings file is never overwritten.
        try Data("mine".utf8).write(to: target)
        ConfigStore.migrateLegacyConfig(to: target, appSupport: root)
        XCTAssertEqual(try String(contentsOf: target, encoding: .utf8), "mine")
    }
}

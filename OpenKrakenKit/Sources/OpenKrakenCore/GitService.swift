import Foundation

public actor UndoManagerStore {
    private var undoStacks: [String: [UndoSnapshot]] = [:]
    private var redoStacks: [String: [UndoSnapshot]] = [:]

    public init() {}

    public func record(repoPath: String, snapshot: UndoSnapshot) {
        if snapshot.preSha == snapshot.postSha && snapshot.preRef == snapshot.postRef {
            return
        }
        var stack = undoStacks[repoPath] ?? []
        stack.append(snapshot)
        if stack.count > 30 { stack.removeFirst() }
        undoStacks[repoPath] = stack
        redoStacks[repoPath] = []
    }

    public func info(repoPath: String) -> UndoStateInfo {
        let u = undoStacks[repoPath] ?? []
        let r = redoStacks[repoPath] ?? []
        return UndoStateInfo(
            canUndo: !u.isEmpty,
            canRedo: !r.isEmpty,
            undoLabel: u.last?.label,
            redoLabel: r.last?.label
        )
    }

    public func undo(repoPath: String) async throws -> String {
        guard var stack = undoStacks[repoPath], let snap = stack.popLast() else {
            throw GitError.commandFailed("Nothing to undo")
        }
        undoStacks[repoPath] = stack
        do {
            try await restoreState(repoPath: repoPath, targetRef: snap.preRef, targetSha: snap.preSha)
            var r = redoStacks[repoPath] ?? []
            r.append(snap)
            redoStacks[repoPath] = r
            return "Undid: \(snap.label)"
        } catch {
            var s = undoStacks[repoPath] ?? []
            s.append(snap)
            undoStacks[repoPath] = s
            throw error
        }
    }

    public func redo(repoPath: String) async throws -> String {
        guard var stack = redoStacks[repoPath], let snap = stack.popLast() else {
            throw GitError.commandFailed("Nothing to redo")
        }
        redoStacks[repoPath] = stack
        do {
            try await restoreState(repoPath: repoPath, targetRef: snap.postRef, targetSha: snap.postSha)
            var u = undoStacks[repoPath] ?? []
            u.append(snap)
            undoStacks[repoPath] = u
            return "Redid: \(snap.label)"
        } catch {
            var r = redoStacks[repoPath] ?? []
            r.append(snap)
            redoStacks[repoPath] = r
            throw error
        }
    }

    private func restoreState(repoPath: String, targetRef: String?, targetSha: String) async throws {
        if let branch = targetRef {
            let curOut = try? await GitRunner.runRaw(repoPath: repoPath, args: ["symbolic-ref", "--short", "HEAD"])
            let current = curOut?.exitCode == 0 ? curOut?.stdout.trimmingCharacters(in: .whitespacesAndNewlines) : nil
            if current == branch {
                _ = try await GitRunner.run(repoPath: repoPath, args: ["reset", "--mixed", targetSha])
            } else {
                _ = try await GitRunner.run(repoPath: repoPath, args: ["branch", "-f", branch, targetSha])
                _ = try await GitRunner.run(repoPath: repoPath, args: ["checkout", branch])
            }
        } else {
            _ = try await GitRunner.run(repoPath: repoPath, args: ["checkout", "--detach", targetSha])
        }
    }
}

public enum GitService {
    // MARK: - Log & Graph

    public static func parseDecorations(_ raw: String, headBranch: String?) -> [RefLabel] {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        return trimmed.split(separator: ",").compactMap { part in
            let token = part.trimmingCharacters(in: .whitespacesAndNewlines)
            if token.isEmpty { return nil }
            if token.hasPrefix("HEAD -> ") {
                let rest = String(token.dropFirst("HEAD -> ".count))
                let clean = rest.hasPrefix("refs/heads/") ? String(rest.dropFirst("refs/heads/".count)) : rest
                return RefLabel(name: clean, fullName: "refs/heads/\(clean)", kind: "local", isHead: true)
            }
            if token == "HEAD" {
                return RefLabel(name: "HEAD", fullName: "HEAD", kind: "head", isHead: true)
            }
            if token.hasPrefix("tag: ") {
                let tag = String(token.dropFirst("tag: ".count))
                let clean = tag.hasPrefix("refs/tags/") ? String(tag.dropFirst("refs/tags/".count)) : tag
                return RefLabel(name: clean, fullName: "refs/tags/\(clean)", kind: "tag", isHead: false)
            }
            if token.hasPrefix("refs/heads/") {
                let clean = String(token.dropFirst("refs/heads/".count))
                return RefLabel(name: clean, fullName: token, kind: "local", isHead: headBranch == clean)
            }
            if token.hasPrefix("refs/remotes/") {
                let clean = String(token.dropFirst("refs/remotes/".count))
                if clean.hasSuffix("/HEAD") { return nil }
                let remote = clean.split(separator: "/").first.map(String.init)
                return RefLabel(name: clean, fullName: token, kind: "remote", isHead: false, remote: remote)
            }
            if token.hasPrefix("refs/tags/") {
                let clean = String(token.dropFirst("refs/tags/".count))
                return RefLabel(name: clean, fullName: token, kind: "tag", isHead: false)
            }
            return nil
        }
    }

    public static func parseGitLogRecords(_ raw: String, headBranch: String?) -> [CommitInfo] {
        var commits: [CommitInfo] = []
        for rec in raw.split(separator: "\u{1e}", omittingEmptySubsequences: true) {
            let trimmed = String(rec).trimmingCharacters(in: CharacterSet.newlines)
            if trimmed.isEmpty { continue }
            let fields = trimmed.split(separator: "\u{1f}", omittingEmptySubsequences: false).map(String.init)
            if fields.count < 11 { continue }
            let sha = fields[0].trimmingCharacters(in: .whitespacesAndNewlines)
            if sha.isEmpty { continue }
            let shortSha = String(sha.prefix(7))
            let parents = fields[1].split(whereSeparator: \.isWhitespace).map(String.init)
            let subject = fields.count > 11 ? fields[11] : ""
            let body = (fields.count > 12 ? fields[12] : "").trimmingCharacters(in: .whitespacesAndNewlines)
            commits.append(
                CommitInfo(
                    sha: sha,
                    shortSha: shortSha,
                    parents: parents,
                    authorName: fields[2],
                    authorEmail: fields[3],
                    authorTimestamp: Int64(fields[4].trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0,
                    committerName: fields[5],
                    committerEmail: fields[6],
                    committerTimestamp: Int64(fields[7].trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0,
                    subject: subject,
                    body: body,
                    refs: parseDecorations(fields[8], headBranch: headBranch),
                    gpgStatus: fields[9].trimmingCharacters(in: .whitespacesAndNewlines),
                    gpgSigner: fields[10].trimmingCharacters(in: .whitespacesAndNewlines)
                )
            )
        }
        return commits
    }

    public static func getCommitGraph(
        repoPath: String,
        limit: Int = 350,
        skip: Int = 0,
        search: String? = nil,
        branchFilter: String? = nil
    ) async throws -> [CommitInfo] {
        let headOut = try? await GitRunner.runRaw(repoPath: repoPath, args: ["symbolic-ref", "--short", "HEAD"])
        let headBranch = headOut?.exitCode == 0 ? headOut?.stdout.trimmingCharacters(in: .whitespacesAndNewlines) : nil

        let fmt = "%x1e%H%x1f%P%x1f%an%x1f%ae%x1f%at%x1f%cn%x1f%ce%x1f%ct%x1f%D%x1f%G?%x1f%GS%x1f%s%x1f%b"
        var args = [
            "log", "--topo-order", "--date-order", "--decorate=full",
            "--format=\(fmt)", "--max-count=\(limit)", "--skip=\(skip)"
        ]
        if let bf = branchFilter?.trimmingCharacters(in: .whitespacesAndNewlines), !bf.isEmpty {
            args.append(bf)
        } else {
            args.append("--all")
        }
        if let q = search?.trimmingCharacters(in: .whitespacesAndNewlines), !q.isEmpty {
            args.append("--regexp-ignore-case")
            args.append("--grep=\(q)")
        }

        let out = try await GitRunner.runRaw(repoPath: repoPath, args: args)
        if out.exitCode != 0 {
            if out.stderr.contains("does not have any commits yet") || out.stderr.contains("bad default revision 'HEAD'") {
                return []
            }
            throw GitError.commandFailed(out.stderr.trimmingCharacters(in: .whitespacesAndNewlines))
        }

        var commits = parseGitLogRecords(out.stdout, headBranch: headBranch)

        if skip == 0 && (search?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true) {
            if let so = try? await GitRunner.runRaw(repoPath: repoPath, args: ["stash", "list", "--format=%H%x1f%gd%x1f%gs%x1f%at%x1f%P"]), so.exitCode == 0 {
                var stashMap: [String: (Int, String)] = [:]
                for (idx, line) in so.stdout.split(separator: "\n").enumerated() {
                    let parts = line.split(separator: "\u{1f}", omittingEmptySubsequences: false).map(String.init)
                    if parts.count >= 2 {
                        stashMap[parts[0].trimmingCharacters(in: .whitespacesAndNewlines)] = (idx, parts[1].trimmingCharacters(in: .whitespacesAndNewlines))
                    }
                }
                for i in commits.indices {
                    if let (idx, gd) = stashMap[commits[i].sha] {
                        commits[i].isStash = true
                        commits[i].stashIndex = idx
                        commits[i].refs.append(RefLabel(name: gd, fullName: gd, kind: "stash", isHead: false))
                        if commits[i].parents.count > 1 {
                            commits[i].parents = [commits[i].parents[0]]
                        }
                    }
                }
            }
        }
        return commits
    }

    public static func getCommitFiles(repoPath: String, sha: String) async throws -> [CommitFileChange] {
        let statusOut = try await GitRunner.run(repoPath: repoPath, args: ["diff-tree", "--no-commit-id", "--name-status", "-r", "-M", "--root", sha])
        let numstatOut = (try? await GitRunner.run(repoPath: repoPath, args: ["diff-tree", "--no-commit-id", "--numstat", "-r", "-M", "--root", sha])) ?? ""

        var stats: [String: (Int, Int)] = [:]
        for line in numstatOut.split(separator: "\n") {
            let parts = line.split(separator: "\t").map(String.init)
            if parts.count >= 3, let path = parts.last {
                stats[path] = (Int(parts[0]) ?? 0, Int(parts[1]) ?? 0)
            }
        }

        var files: [CommitFileChange] = []
        for line in statusOut.split(separator: "\n") {
            let parts = line.split(separator: "\t").map(String.init)
            guard let code = parts.first?.trimmingCharacters(in: .whitespacesAndNewlines), !code.isEmpty else { continue }
            let st = String(code.prefix(1))
            let oldPath: String?
            let path: String
            if (st == "R" || st == "C") && parts.count >= 3 {
                oldPath = parts[1]
                path = parts[2]
            } else if parts.count >= 2 {
                oldPath = nil
                path = parts[1]
            } else {
                continue
            }
            let (add, del) = stats[path] ?? (0, 0)
            files.append(CommitFileChange(path: path, oldPath: oldPath, status: st, additions: add, deletions: del))
        }
        return files
    }

    public static func getFileHistory(repoPath: String, filePath: String, limit: Int = 100) async throws -> [CommitInfo] {
        let fmt = "%x1e%H%x1f%P%x1f%an%x1f%ae%x1f%at%x1f%cn%x1f%ce%x1f%ct%x1f%D%x1f%G?%x1f%GS%x1f%s%x1f%b"
        let out = try await GitRunner.run(
            repoPath: repoPath,
            args: ["log", "--follow", "--decorate=full", "--format=\(fmt)", "--max-count=\(limit)", "--", filePath]
        )
        return parseGitLogRecords(out, headBranch: nil)
    }

    public static func getFileBlame(repoPath: String, filePath: String, rev: String? = nil) async throws -> [BlameLine] {
        var args = ["blame", "--line-porcelain"]
        if let r = rev?.trimmingCharacters(in: .whitespacesAndNewlines), !r.isEmpty { args.append(r) }
        args.append(contentsOf: ["--", filePath])
        let out = try await GitRunner.run(repoPath: repoPath, args: args)

        var lines: [BlameLine] = []
        var curSha = ""
        var curLineNo = 0
        var curAuthor = ""
        var curTime: Int64 = 0
        var curSummary = ""
        var cache: [String: (String, Int64, String)] = [:]

        for rawLine in out.split(separator: "\n", omittingEmptySubsequences: false).map(String.init) {
            if rawLine.hasPrefix("\t") {
                let content = String(rawLine.dropFirst())
                if let cached = cache[curSha] {
                    if curAuthor.isEmpty { curAuthor = cached.0 }
                    if curTime == 0 { curTime = cached.1 }
                    if curSummary.isEmpty { curSummary = cached.2 }
                } else if !curSha.isEmpty {
                    cache[curSha] = (curAuthor, curTime, curSummary)
                }
                lines.append(
                    BlameLine(
                        lineNumber: curLineNo,
                        sha: curSha,
                        shortSha: String(curSha.prefix(7)),
                        author: curAuthor,
                        timestamp: curTime,
                        summary: curSummary,
                        content: content
                    )
                )
            } else if rawLine.hasPrefix("author ") {
                curAuthor = String(rawLine.dropFirst(7))
            } else if rawLine.hasPrefix("author-time ") {
                curTime = Int64(rawLine.dropFirst(12).trimmingCharacters(in: .whitespaces)) ?? 0
            } else if rawLine.hasPrefix("summary ") {
                curSummary = String(rawLine.dropFirst(8))
            } else {
                let parts = rawLine.split(whereSeparator: \.isWhitespace).map(String.init)
                if parts.count >= 3 && parts[0].count == 40 {
                    curSha = parts[0]
                    curLineNo = Int(parts[2]) ?? 0
                    if let cached = cache[curSha] {
                        curAuthor = cached.0
                        curTime = cached.1
                        curSummary = cached.2
                    } else {
                        curAuthor = ""
                        curTime = 0
                        curSummary = ""
                    }
                }
            }
        }
        return lines
    }

    // MARK: - Status

    private static func statusLabel(_ c: Character) -> String {
        switch c {
        case "M": return "modified"
        case "A": return "added"
        case "D": return "deleted"
        case "R": return "renamed"
        case "C": return "copied"
        case "T": return "typechange"
        case "U": return "conflicted"
        case "?": return "untracked"
        default: return "modified"
        }
    }

    public static func parsePorcelainV2(repoPath: String, raw: String, operation: RepoOperationState) -> RepoStatus {
        var headBranch: String?
        var headSha: String?
        var detached = false
        var upstream: String?
        var ahead = 0
        var behind = 0
        var staged: [FileStatusEntry] = []
        var unstaged: [FileStatusEntry] = []
        var untracked: [FileStatusEntry] = []
        var conflicted: [FileStatusEntry] = []

        let records = raw.split(separator: "\0", omittingEmptySubsequences: false).map(String.init)
        var i = 0
        while i < records.count {
            let rec = records[i]
            i += 1
            if rec.isEmpty { continue }

            if rec.hasPrefix("# branch.oid ") {
                let val = String(rec.dropFirst(13)).trimmingCharacters(in: .whitespaces)
                if val != "(initial)" { headSha = val }
            } else if rec.hasPrefix("# branch.head ") {
                let val = String(rec.dropFirst(14)).trimmingCharacters(in: .whitespaces)
                if val == "(detached)" { detached = true; headBranch = nil }
                else { detached = false; headBranch = val }
            } else if rec.hasPrefix("# branch.upstream ") {
                upstream = String(rec.dropFirst(18)).trimmingCharacters(in: .whitespaces)
            } else if rec.hasPrefix("# branch.ab ") {
                for tok in rec.dropFirst(12).split(whereSeparator: \.isWhitespace) {
                    if tok.hasPrefix("+") { ahead = Int(tok.dropFirst()) ?? 0 }
                    else if tok.hasPrefix("-") { behind = Int(tok.dropFirst()) ?? 0 }
                }
            } else if rec.hasPrefix("? ") {
                untracked.append(FileStatusEntry(path: String(rec.dropFirst(2)), oldPath: nil, indexStatus: "?", worktreeStatus: "?", statusLabel: "untracked"))
            } else if rec.hasPrefix("1 ") {
                let parts = rec.split(separator: " ", maxSplits: 8, omittingEmptySubsequences: false).map(String.init)
                if parts.count == 9 {
                    let xy = Array(parts[1])
                    let x = xy.first ?? "."
                    let y = xy.count > 1 ? xy[1] : "."
                    let p = parts[8]
                    if x != "." && x != "?" {
                        staged.append(FileStatusEntry(path: p, oldPath: nil, indexStatus: String(x), worktreeStatus: String(y), statusLabel: statusLabel(x)))
                    }
                    if y != "." && y != "?" {
                        unstaged.append(FileStatusEntry(path: p, oldPath: nil, indexStatus: String(x), worktreeStatus: String(y), statusLabel: statusLabel(y)))
                    }
                }
            } else if rec.hasPrefix("2 ") {
                let parts = rec.split(separator: " ", maxSplits: 9, omittingEmptySubsequences: false).map(String.init)
                let orig = i < records.count ? records[i] : nil
                if orig != nil { i += 1 }
                if parts.count == 10 {
                    let xy = Array(parts[1])
                    let x = xy.first ?? "."
                    let y = xy.count > 1 ? xy[1] : "."
                    let p = parts[9]
                    if x != "." {
                        staged.append(FileStatusEntry(path: p, oldPath: orig, indexStatus: String(x), worktreeStatus: String(y), statusLabel: statusLabel(x)))
                    }
                    if y != "." {
                        unstaged.append(FileStatusEntry(path: p, oldPath: orig, indexStatus: String(x), worktreeStatus: String(y), statusLabel: statusLabel(y)))
                    }
                }
            } else if rec.hasPrefix("u ") {
                let parts = rec.split(separator: " ", maxSplits: 10, omittingEmptySubsequences: false).map(String.init)
                if parts.count == 11 {
                    let xy = Array(parts[1])
                    let x = xy.first ?? "U"
                    let y = xy.count > 1 ? xy[1] : "U"
                    conflicted.append(FileStatusEntry(path: parts[10], oldPath: nil, indexStatus: String(x), worktreeStatus: String(y), statusLabel: "conflicted"))
                }
            }
        }

        return RepoStatus(
            repoPath: repoPath,
            headBranch: headBranch,
            headSha: headSha,
            detached: detached,
            upstream: upstream,
            ahead: ahead,
            behind: behind,
            staged: staged,
            unstaged: unstaged,
            untracked: untracked,
            conflicted: conflicted,
            operation: operation
        )
    }

    public static func detectOperationState(repoPath: String) async -> RepoOperationState {
        let gitDirOut = try? await GitRunner.runRaw(repoPath: repoPath, args: ["rev-parse", "--git-dir"])
        let gitDir: URL
        if let gd = gitDirOut, gd.exitCode == 0 {
            let trimmed = gd.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.hasPrefix("/") { gitDir = URL(fileURLWithPath: trimmed) }
            else { gitDir = URL(fileURLWithPath: repoPath).appendingPathComponent(trimmed) }
        } else {
            gitDir = URL(fileURLWithPath: repoPath).appendingPathComponent(".git")
        }

        let fm = FileManager.default
        if fm.fileExists(atPath: gitDir.appendingPathComponent("rebase-merge").path) || fm.fileExists(atPath: gitDir.appendingPathComponent("rebase-apply").path) {
            let headName = try? String(contentsOf: gitDir.appendingPathComponent("rebase-merge/head-name"), encoding: .utf8)
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: "refs/heads/", with: "")
            return RepoOperationState(kind: "rebase", ontoOrHead: headName)
        }
        if fm.fileExists(atPath: gitDir.appendingPathComponent("MERGE_HEAD").path) {
            let mh = (try? String(contentsOf: gitDir.appendingPathComponent("MERGE_HEAD"), encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines)
            return RepoOperationState(kind: "merge", ontoOrHead: mh.map { String($0.prefix(7)) })
        }
        if fm.fileExists(atPath: gitDir.appendingPathComponent("CHERRY_PICK_HEAD").path) {
            let cp = (try? String(contentsOf: gitDir.appendingPathComponent("CHERRY_PICK_HEAD"), encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines)
            return RepoOperationState(kind: "cherry-pick", ontoOrHead: cp.map { String($0.prefix(7)) })
        }
        if fm.fileExists(atPath: gitDir.appendingPathComponent("REVERT_HEAD").path) {
            let rv = (try? String(contentsOf: gitDir.appendingPathComponent("REVERT_HEAD"), encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines)
            return RepoOperationState(kind: "revert", ontoOrHead: rv.map { String($0.prefix(7)) })
        }
        if fm.fileExists(atPath: gitDir.appendingPathComponent("BISECT_LOG").path) {
            return RepoOperationState(kind: "bisect", ontoOrHead: nil)
        }
        return .none
    }

    public static func getRepoStatus(repoPath: String) async throws -> RepoStatus {
        let op = await detectOperationState(repoPath: repoPath)
        let out = try await GitRunner.runRaw(repoPath: repoPath, args: ["status", "--porcelain=v2", "--branch", "-z", "-uall"])
        if out.exitCode != 0 {
            throw GitError.commandFailed(out.stderr.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return parsePorcelainV2(repoPath: repoPath, raw: out.stdout, operation: op)
    }

    // MARK: - Diff & Staging

    public static func parseUnifiedDiff(path: String, raw: String) -> FileDiff {
        var hunks: [DiffHunk] = []
        var isBinary = false
        var oldPath: String?

        var curHunk: DiffHunk?
        var oldCursor = 0
        var newCursor = 0

        for line in raw.split(separator: "\n", omittingEmptySubsequences: false).map(String.init) {
            if line.hasPrefix("Binary files ") || line == "GIT binary patch" {
                isBinary = true
                continue
            }
            if line.hasPrefix("rename from ") {
                oldPath = String(line.dropFirst("rename from ".count))
                continue
            }
            if line.hasPrefix("@@ ") {
                if let h = curHunk { hunks.append(h) }
                let (os, ol, ns, nl) = parseHunkHeader(line)
                oldCursor = os
                newCursor = ns
                curHunk = DiffHunk(index: hunks.count, header: line, oldStart: os, oldLines: ol, newStart: ns, newLines: nl, lines: [])
                continue
            }
            guard var hunk = curHunk else { continue }
            if line.hasPrefix("+") {
                hunk.lines.append(DiffLine(kind: "add", oldLine: nil, newLine: newCursor, content: String(line.dropFirst())))
                newCursor += 1
            } else if line.hasPrefix("-") {
                hunk.lines.append(DiffLine(kind: "del", oldLine: oldCursor, newLine: nil, content: String(line.dropFirst())))
                oldCursor += 1
            } else if line.hasPrefix(" ") {
                hunk.lines.append(DiffLine(kind: "context", oldLine: oldCursor, newLine: newCursor, content: String(line.dropFirst())))
                oldCursor += 1
                newCursor += 1
            } else if line.hasPrefix("\\") {
                hunk.lines.append(DiffLine(kind: "meta", oldLine: nil, newLine: nil, content: line))
            }
            curHunk = hunk
        }
        if let h = curHunk { hunks.append(h) }
        return FileDiff(path: path, oldPath: oldPath, isBinary: isBinary, hunks: hunks)
    }

    private static func parseHunkHeader(_ header: String) -> (Int, Int, Int, Int) {
        var os = 1, ol = 0, ns = 1, nl = 0
        if let after = header.range(of: "@@ "), let end = header.range(of: " @@", range: after.upperBound..<header.endIndex) {
            let parts = header[after.upperBound..<end.lowerBound].split(whereSeparator: \.isWhitespace).map(String.init)
            if let oldP = parts.first, oldP.hasPrefix("-") {
                let nums = oldP.dropFirst().split(separator: ",").map(String.init)
                os = Int(nums.first ?? "1") ?? 1
                ol = nums.count > 1 ? (Int(nums[1]) ?? 1) : 1
            }
            if parts.count > 1, parts[1].hasPrefix("+") {
                let nums = parts[1].dropFirst().split(separator: ",").map(String.init)
                ns = Int(nums.first ?? "1") ?? 1
                nl = nums.count > 1 ? (Int(nums[1]) ?? 1) : 1
            }
        }
        return (os, ol, ns, nl)
    }

    public static func getFileDiff(repoPath: String, filePath: String, mode: String, sha: String? = nil) async throws -> FileDiff {
        if mode == "untracked" {
            let fullURL = URL(fileURLWithPath: repoPath).appendingPathComponent(filePath)
            let data = try Data(contentsOf: fullURL)
            if data.prefix(8192).contains(0) {
                return FileDiff(path: filePath, oldPath: nil, isBinary: true, hunks: [])
            }
            let text = String(decoding: data, as: UTF8.self)
            let rawLines = text.split(separator: "\n", omittingEmptySubsequences: false).prefix(5000)
            let dLines = rawLines.enumerated().map { DiffLine(kind: "add", oldLine: nil, newLine: $0.offset + 1, content: String($0.element)) }
            let hunks = dLines.isEmpty ? [] : [DiffHunk(index: 0, header: "@@ -0,0 +1,\(dLines.count) @@ (New untracked file)", oldStart: 0, oldLines: 0, newStart: 1, newLines: dLines.count, lines: dLines)]
            return FileDiff(path: filePath, oldPath: nil, isBinary: false, hunks: hunks)
        }

        let raw: String
        switch mode {
        case "staged":
            raw = try await GitRunner.run(repoPath: repoPath, args: ["diff", "--cached", "--no-color", "-U3", "--", filePath])
        case "commit":
            guard let sha else { throw GitError.commandFailed("Commit SHA required") }
            raw = try await GitRunner.run(repoPath: repoPath, args: ["show", "--format=", "--no-color", "-U3", sha, "--", filePath])
        case "stash":
            guard let sha else { throw GitError.commandFailed("Stash SHA required") }
            raw = try await GitRunner.run(repoPath: repoPath, args: ["stash", "show", "-p", "--include-untracked", sha, "--", filePath])
        default:
            let out = try await GitRunner.runRaw(repoPath: repoPath, args: ["diff", "--no-color", "-U3", "--", filePath])
            if out.exitCode != 0 { throw GitError.commandFailed(out.stderr) }
            if out.stdout.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let fullURL = URL(fileURLWithPath: repoPath).appendingPathComponent(filePath)
                if FileManager.default.fileExists(atPath: fullURL.path) {
                    let check = try? await GitRunner.runRaw(repoPath: repoPath, args: ["ls-files", "--error-unmatch", "--", filePath])
                    if check?.exitCode != 0 {
                        return try await getFileDiff(repoPath: repoPath, filePath: filePath, mode: "untracked")
                    }
                }
            }
            raw = out.stdout
        }
        return parseUnifiedDiff(path: filePath, raw: raw)
    }

    public static func stageFiles(repoPath: String, paths: [String]) async throws {
        if paths.isEmpty {
            _ = try await GitRunner.run(repoPath: repoPath, args: ["add", "-A"])
        } else {
            _ = try await GitRunner.run(repoPath: repoPath, args: ["add", "--"] + paths)
        }
    }

    public static func unstageFiles(repoPath: String, paths: [String]) async throws {
        let hasHead = (try? await GitRunner.runRaw(repoPath: repoPath, args: ["rev-parse", "--verify", "HEAD"]))?.exitCode == 0
        if paths.isEmpty {
            if hasHead {
                _ = try await GitRunner.run(repoPath: repoPath, args: ["reset", "HEAD"])
            } else {
                _ = try await GitRunner.run(repoPath: repoPath, args: ["rm", "--cached", "-r", "."])
            }
        } else if hasHead {
            _ = try await GitRunner.run(repoPath: repoPath, args: ["reset", "HEAD", "--"] + paths)
        } else {
            _ = try await GitRunner.run(repoPath: repoPath, args: ["rm", "--cached", "--"] + paths)
        }
    }

    public static func discardFiles(repoPath: String, paths: [String]) async throws {
        if paths.isEmpty {
            _ = try await GitRunner.run(repoPath: repoPath, args: ["checkout", "--", "."])
            _ = try await GitRunner.run(repoPath: repoPath, args: ["clean", "-fd"])
            return
        }
        for p in paths {
            let tracked = (try? await GitRunner.runRaw(repoPath: repoPath, args: ["ls-files", "--error-unmatch", "--", p]))?.exitCode == 0
            if tracked {
                _ = try await GitRunner.run(repoPath: repoPath, args: ["checkout", "--", p])
            } else {
                let url = URL(fileURLWithPath: repoPath).appendingPathComponent(p)
                if FileManager.default.fileExists(atPath: url.path) {
                    try FileManager.default.removeItem(at: url)
                }
            }
        }
    }

    public static func applyHunkAction(
        repoPath: String,
        filePath: String,
        hunkIndex: Int,
        action: String,
        lineIndices: [Int]? = nil
    ) async throws {
        let diffMode = action == "unstage" ? "staged" : "unstaged"
        let diff = try await getFileDiff(repoPath: repoPath, filePath: filePath, mode: diffMode)
        guard hunkIndex >= 0, hunkIndex < diff.hunks.count else {
            throw GitError.commandFailed("Hunk \(hunkIndex) not found")
        }
        let hunk = diff.hunks[hunkIndex]
        let reverse = action == "unstage" || action == "discard"
        var patch = "diff --git a/\(filePath) b/\(filePath)\n--- a/\(filePath)\n+++ b/\(filePath)\n"

        if let selected = lineIndices {
            let selSet = Set(selected)
            var oldCount = 0
            var newCount = 0
            var body = ""
            for (idx, line) in hunk.lines.enumerated() {
                let isSel = selSet.contains(idx)
                switch line.kind {
                case "context":
                    oldCount += 1; newCount += 1; body += " \(line.content)\n"
                case "add":
                    if isSel { newCount += 1; body += "+\(line.content)\n" }
                    else if reverse { oldCount += 1; newCount += 1; body += " \(line.content)\n" }
                case "del":
                    if isSel { oldCount += 1; body += "-\(line.content)\n" }
                    else if !reverse { oldCount += 1; newCount += 1; body += " \(line.content)\n" }
                default: break
                }
            }
            patch += "@@ -\(hunk.oldStart),\(oldCount) +\(hunk.newStart),\(newCount) @@\n\(body)"
        } else {
            patch += "\(hunk.header)\n"
            for line in hunk.lines {
                let prefix = line.kind == "add" ? "+" : (line.kind == "del" ? "-" : (line.kind == "meta" ? "" : " "))
                patch += "\(prefix)\(line.content)\n"
            }
        }

        var args = ["apply", "--unidiff-zero", "--whitespace=nowarn"]
        if action == "stage" { args.append("--cached") }
        else if action == "unstage" { args.append(contentsOf: ["--cached", "--reverse"]) }
        else if action == "discard" { args.append("--reverse") }

        _ = try await GitRunner.run(repoPath: repoPath, args: args, stdinData: patch)
    }

    // MARK: - Branches, Commits, Sync, Tags, Stashes

    public static func captureHead(repoPath: String) async -> (String?, String)? {
        guard let shaOut = try? await GitRunner.runRaw(repoPath: repoPath, args: ["rev-parse", "HEAD"]), shaOut.exitCode == 0 else {
            return nil
        }
        let sha = shaOut.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        let brOut = try? await GitRunner.runRaw(repoPath: repoPath, args: ["symbolic-ref", "--short", "HEAD"])
        let branch = brOut?.exitCode == 0 ? brOut?.stdout.trimmingCharacters(in: .whitespacesAndNewlines) : nil
        return (branch, sha)
    }

    public static func listBranches(repoPath: String) async throws -> [BranchInfo] {
        let out = try await GitRunner.run(
            repoPath: repoPath,
            args: [
                "for-each-ref",
                "--format=%(refname:short)%1f%(refname)%1f%(HEAD)%1f%(objectname)%1f%(upstream:short)%1f%(upstream:track)%1f%(contents:subject)",
                "refs/heads", "refs/remotes"
            ]
        )
        var branches: [BranchInfo] = []
        for line in out.split(separator: "\n") {
            let parts = line.split(separator: "\u{1f}", omittingEmptySubsequences: false).map(String.init)
            if parts.count < 7 { continue }
            let name = parts[0]
            let fullName = parts[1]
            if fullName.hasSuffix("/HEAD") { continue }
            let isHead = parts[2].trimmingCharacters(in: .whitespaces) == "*"
            let upstream = parts[4].trimmingCharacters(in: .whitespaces).isEmpty ? nil : parts[4].trimmingCharacters(in: .whitespaces)
            let track = parts[5]
            let ahead = extractTrackCount(track, prefix: "ahead ")
            let behind = extractTrackCount(track, prefix: "behind ")
            let isRemote = fullName.hasPrefix("refs/remotes/")
            let remoteName = isRemote ? name.split(separator: "/").first.map(String.init) : nil
            branches.append(
                BranchInfo(
                    name: name,
                    fullName: fullName,
                    isRemote: isRemote,
                    remoteName: remoteName,
                    isHead: isHead,
                    sha: parts[3],
                    upstream: upstream,
                    ahead: ahead,
                    behind: behind,
                    lastCommitSubject: parts[6]
                )
            )
        }
        return branches
    }

    private static func extractTrackCount(_ track: String, prefix: String) -> Int {
        guard let r = track.range(of: prefix) else { return 0 }
        let digits = track[r.upperBound...].prefix(while: \.isNumber)
        return Int(digits) ?? 0
    }

    public static func checkoutTarget(repoPath: String, target: String) async throws -> String {
        if target.hasPrefix("origin/") {
            let candidate = String(target.dropFirst("origin/".count))
            let exists = (try? await GitRunner.runRaw(repoPath: repoPath, args: ["show-ref", "--verify", "--quiet", "refs/heads/\(candidate)"]))?.exitCode == 0
            if !exists {
                return try await GitRunner.run(repoPath: repoPath, args: ["checkout", "--track", target])
            }
        }
        return try await GitRunner.run(repoPath: repoPath, args: ["checkout", target])
    }

    public static func createBranch(repoPath: String, name: String, startPoint: String? = nil, checkout: Bool = true) async throws -> String {
        var args = checkout ? ["checkout", "-b", name] : ["branch", name]
        if let sp = startPoint?.trimmingCharacters(in: .whitespacesAndNewlines), !sp.isEmpty { args.append(sp) }
        return try await GitRunner.run(repoPath: repoPath, args: args)
    }

    public static func deleteBranch(repoPath: String, name: String, force: Bool = false) async throws -> String {
        try await GitRunner.run(repoPath: repoPath, args: ["branch", force ? "-D" : "-d", name])
    }

    public static func commitChanges(repoPath: String, summary: String, description: String, amend: Bool, sign: Bool, profile: ProfileConfig? = nil) async throws -> String {
        var msg = summary.trimmingCharacters(in: .whitespacesAndNewlines)
        let desc = description.trimmingCharacters(in: .whitespacesAndNewlines)
        if !desc.isEmpty { msg += "\n\n\(desc)" }
        if msg.isEmpty { throw GitError.commandFailed("Commit message cannot be empty") }
        var args = ["commit", "-m", msg]
        if amend { args.append("--amend") }
        if sign {
            if let key = profile?.gpgKeyId.trimmingCharacters(in: .whitespacesAndNewlines), !key.isEmpty {
                args.append("-S\(key)")
            } else {
                args.append("-S")
            }
        }
        return try await GitRunner.run(repoPath: repoPath, args: args, profile: profile)
    }

    public static func mergeBranch(repoPath: String, source: String, mode: String = "default", profile: ProfileConfig? = nil) async throws -> String {
        var args = ["merge"]
        if mode == "no-ff" { args.append("--no-ff") }
        else if mode == "squash" { args.append("--squash") }
        args.append(source)
        let out = try await GitRunner.runRaw(repoPath: repoPath, args: args, profile: profile)
        if out.exitCode == 0 { return out.stdout }
        if out.stdout.contains("CONFLICT") || out.stderr.contains("CONFLICT") {
            return "CONFLICT: Merge produced conflicts. Resolve them in the 3-way conflict editor."
        }
        throw GitError.commandFailed(!out.stderr.isEmpty ? out.stderr : out.stdout)
    }

    public static func rebaseBranch(repoPath: String, onto: String, profile: ProfileConfig? = nil) async throws -> String {
        let out = try await GitRunner.runRaw(repoPath: repoPath, args: ["rebase", onto], profile: profile)
        if out.exitCode == 0 { return out.stdout }
        if out.stdout.contains("CONFLICT") || out.stderr.contains("CONFLICT") {
            return "CONFLICT: Rebase paused with conflicts."
        }
        throw GitError.commandFailed(!out.stderr.isEmpty ? out.stderr : out.stdout)
    }

    public static func cherryPickCommit(repoPath: String, sha: String, profile: ProfileConfig? = nil) async throws -> String {
        let out = try await GitRunner.runRaw(repoPath: repoPath, args: ["cherry-pick", sha], profile: profile)
        if out.exitCode == 0 { return out.stdout }
        if out.stdout.contains("CONFLICT") || out.stderr.contains("CONFLICT") { return "CONFLICT: Cherry-pick paused with conflicts." }
        throw GitError.commandFailed(out.stderr)
    }

    public static func revertCommit(repoPath: String, sha: String, profile: ProfileConfig? = nil) async throws -> String {
        let out = try await GitRunner.runRaw(repoPath: repoPath, args: ["revert", "--no-edit", sha], profile: profile)
        if out.exitCode == 0 { return out.stdout }
        if out.stdout.contains("CONFLICT") || out.stderr.contains("CONFLICT") { return "CONFLICT: Revert paused with conflicts." }
        throw GitError.commandFailed(out.stderr)
    }

    public static func resetToCommit(repoPath: String, sha: String, mode: String) async throws -> String {
        let flag = mode == "soft" ? "--soft" : (mode == "hard" ? "--hard" : "--mixed")
        return try await GitRunner.run(repoPath: repoPath, args: ["reset", flag, sha])
    }

    public static func fetchAll(repoPath: String, profile: ProfileConfig? = nil) async throws -> String {
        try await GitRunner.run(repoPath: repoPath, args: ["fetch", "--all", "--prune", "--tags"], profile: profile)
    }

    public static func pullRepo(repoPath: String, mode: String = "default", profile: ProfileConfig? = nil) async throws -> String {
        var args = ["pull"]
        if mode == "ff-only" { args.append("--ff-only") }
        else if mode == "rebase" { args.append("--rebase") }
        let out = try await GitRunner.runRaw(repoPath: repoPath, args: args, profile: profile)
        if out.exitCode == 0 { return out.stdout }
        if out.stdout.contains("CONFLICT") || out.stderr.contains("CONFLICT") { return "CONFLICT: Pull produced conflicts." }
        throw GitError.commandFailed(!out.stderr.isEmpty ? out.stderr : out.stdout)
    }

    public static func pushRepo(repoPath: String, forceWithLease: Bool = false, includeTags: Bool = false, profile: ProfileConfig? = nil) async throws -> String {
        let brOut = try await GitRunner.runRaw(repoPath: repoPath, args: ["symbolic-ref", "--short", "HEAD"])
        let branch = brOut.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasUp = (try? await GitRunner.runRaw(repoPath: repoPath, args: ["rev-parse", "--abbrev-ref", "--symbolic-full-name", "@{u}"]))?.exitCode == 0
        var args = ["push"]
        if forceWithLease { args.append("--force-with-lease") }
        if includeTags { args.append("--tags") }
        if !hasUp && !branch.isEmpty { args.append(contentsOf: ["-u", "origin", branch]) }
        return try await GitRunner.run(repoPath: repoPath, args: args, profile: profile)
    }

    public static func listRemotes(repoPath: String) async throws -> [RemoteInfo] {
        let out = try await GitRunner.run(repoPath: repoPath, args: ["remote", "-v"])
        var map: [String: RemoteInfo] = [:]
        for line in out.split(separator: "\n") {
            let parts = line.split(whereSeparator: \.isWhitespace).map(String.init)
            if parts.count >= 3 {
                var info = map[parts[0]] ?? RemoteInfo(name: parts[0], fetchUrl: parts[1], pushUrl: parts[1])
                if parts[2].contains("fetch") { info.fetchUrl = parts[1] }
                else if parts[2].contains("push") { info.pushUrl = parts[1] }
                map[parts[0]] = info
            }
        }
        return map.values.sorted { $0.name < $1.name }
    }

    public static func addRemote(repoPath: String, name: String, url: String) async throws -> String {
        try await GitRunner.run(repoPath: repoPath, args: ["remote", "add", name, url])
    }

    public static func listTags(repoPath: String) async throws -> [TagInfo] {
        let out = try await GitRunner.run(repoPath: repoPath, args: ["for-each-ref", "--sort=-creatordate", "--format=%(refname:short)%1f%(objectname)%1f%(contents:subject)%1f%(taggername)%1f%(creatordate:unix)", "refs/tags"])
        return out.split(separator: "\n").compactMap { line in
            let parts = line.split(separator: "\u{1f}", omittingEmptySubsequences: false).map(String.init)
            guard parts.count >= 5 else { return nil }
            return TagInfo(name: parts[0], sha: parts[1], message: parts[2], tagger: parts[3], dateTimestamp: Int64(parts[4].trimmingCharacters(in: .whitespaces)) ?? 0)
        }
    }

    public static func createTag(repoPath: String, name: String, target: String? = nil, message: String? = nil, profile: ProfileConfig? = nil) async throws -> String {
        var args = ["tag"]
        if let msg = message?.trimmingCharacters(in: .whitespacesAndNewlines), !msg.isEmpty {
            args.append(contentsOf: ["-a", name, "-m", msg])
        } else {
            args.append(name)
        }
        if let t = target?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty { args.append(t) }
        return try await GitRunner.run(repoPath: repoPath, args: args, profile: profile)
    }

    public static func deleteTag(repoPath: String, name: String) async throws -> String {
        try await GitRunner.run(repoPath: repoPath, args: ["tag", "-d", name])
    }

    public static func listStashes(repoPath: String) async throws -> [StashEntry] {
        let out = try await GitRunner.runRaw(repoPath: repoPath, args: ["stash", "list", "--format=%gd%x1f%H%x1f%gs%x1f%at"])
        guard out.exitCode == 0 else { return [] }
        return out.stdout.split(separator: "\n").enumerated().compactMap { idx, line in
            let parts = line.split(separator: "\u{1f}", omittingEmptySubsequences: false).map(String.init)
            guard parts.count >= 4 else { return nil }
            let gs = parts[2]
            let afterPrefix = gs.hasPrefix("WIP on ") ? String(gs.dropFirst(7)) : (gs.hasPrefix("On ") ? String(gs.dropFirst(3)) : "")
            let branch = afterPrefix.split(separator: ":").first.map(String.init)?.trimmingCharacters(in: .whitespaces) ?? ""
            return StashEntry(index: idx, name: parts[0], sha: parts[1], branch: branch, message: gs, timestamp: Int64(parts[3].trimmingCharacters(in: .whitespaces)) ?? 0)
        }
    }

    public static func createStash(repoPath: String, message: String? = nil, includeUntracked: Bool = true, profile: ProfileConfig? = nil) async throws -> String {
        var args = ["stash", "push"]
        if includeUntracked { args.append("-u") }
        if let msg = message?.trimmingCharacters(in: .whitespacesAndNewlines), !msg.isEmpty {
            args.append(contentsOf: ["-m", msg])
        }
        return try await GitRunner.run(repoPath: repoPath, args: args, profile: profile)
    }

    public static func applyStash(repoPath: String, index: Int) async throws -> String {
        try await GitRunner.run(repoPath: repoPath, args: ["stash", "apply", "stash@{\(index)}"])
    }

    public static func popStash(repoPath: String, index: Int) async throws -> String {
        try await GitRunner.run(repoPath: repoPath, args: ["stash", "pop", "stash@{\(index)}"])
    }

    public static func dropStash(repoPath: String, index: Int) async throws -> String {
        try await GitRunner.run(repoPath: repoPath, args: ["stash", "drop", "stash@{\(index)}"])
    }

    // MARK: - 3-Way Conflicts

    public static func parseConflictBlocks(content: String) -> [ConflictBlock] {
        let lines = content.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        var blocks: [ConflictBlock] = []
        var i = 0
        while i < lines.count {
            if lines[i].hasPrefix("<<<<<<< ") {
                let startLine = i
                let oursLabel = String(lines[i].dropFirst(8)).trimmingCharacters(in: .whitespaces)
                var oursLines: [String] = []
                var baseLines: [String] = []
                var theirsLines: [String] = []
                var section = 0 // 0=ours, 1=base, 2=theirs
                i += 1
                while i < lines.count {
                    let l = lines[i]
                    if l.hasPrefix("|||||||") { section = 1; i += 1; continue }
                    if l.hasPrefix("=======") { section = 2; i += 1; continue }
                    if l.hasPrefix(">>>>>>> ") {
                        let theirsLabel = String(l.dropFirst(8)).trimmingCharacters(in: .whitespaces)
                        blocks.append(ConflictBlock(index: blocks.count, startLine: startLine, endLine: i, oursLabel: oursLabel, theirsLabel: theirsLabel, oursLines: oursLines, baseLines: baseLines, theirsLines: theirsLines))
                        break
                    }
                    if section == 0 { oursLines.append(l) }
                    else if section == 1 { baseLines.append(l) }
                    else { theirsLines.append(l) }
                    i += 1
                }
            }
            i += 1
        }
        return blocks
    }

    public static func getConflictFile(repoPath: String, filePath: String) async throws -> ConflictFileData {
        let fullURL = URL(fileURLWithPath: repoPath).appendingPathComponent(filePath)
        let working = try String(contentsOf: fullURL, encoding: .utf8)
        let baseOut = (try? await GitRunner.runRaw(repoPath: repoPath, args: ["show", ":1:\(filePath)"]))
        let oursOut = (try? await GitRunner.runRaw(repoPath: repoPath, args: ["show", ":2:\(filePath)"]))
        let theirsOut = (try? await GitRunner.runRaw(repoPath: repoPath, args: ["show", ":3:\(filePath)"]))
        let blocks = parseConflictBlocks(content: working)
        return ConflictFileData(
            path: filePath,
            workingContent: working,
            baseContent: baseOut?.exitCode == 0 ? baseOut!.stdout : "",
            oursContent: oursOut?.exitCode == 0 ? oursOut!.stdout : "",
            theirsContent: theirsOut?.exitCode == 0 ? theirsOut!.stdout : "",
            oursLabel: blocks.first?.oursLabel ?? "HEAD (Current)",
            theirsLabel: blocks.first?.theirsLabel ?? "Incoming",
            blocks: blocks
        )
    }

    public static func resolveConflictFile(repoPath: String, filePath: String, resolvedContent: String) async throws {
        let fullURL = URL(fileURLWithPath: repoPath).appendingPathComponent(filePath)
        try resolvedContent.write(to: fullURL, atomically: true, encoding: .utf8)
        _ = try await GitRunner.run(repoPath: repoPath, args: ["add", "--", filePath])
    }

    public static func abortOperation(repoPath: String, kind: String) async throws -> String {
        switch kind {
        case "merge": return try await GitRunner.run(repoPath: repoPath, args: ["merge", "--abort"])
        case "rebase": return try await GitRunner.run(repoPath: repoPath, args: ["rebase", "--abort"])
        case "cherry-pick": return try await GitRunner.run(repoPath: repoPath, args: ["cherry-pick", "--abort"])
        case "revert": return try await GitRunner.run(repoPath: repoPath, args: ["revert", "--abort"])
        case "bisect": return try await GitRunner.run(repoPath: repoPath, args: ["bisect", "reset"])
        default: throw GitError.commandFailed("No active operation to abort")
        }
    }

    public static func continueOperation(repoPath: String, kind: String) async throws -> String {
        let env = ["GIT_EDITOR": "true"]
        let args: [String]
        switch kind {
        case "merge": args = ["commit", "--no-edit"]
        case "rebase": args = ["rebase", "--continue"]
        case "cherry-pick": args = ["cherry-pick", "--continue"]
        case "revert": args = ["revert", "--continue"]
        default: throw GitError.commandFailed("No active operation to continue")
        }
        let out = try await GitRunner.runRaw(repoPath: repoPath, args: args, extraEnv: env)
        if out.exitCode == 0 { return out.stdout }
        if out.stdout.contains("CONFLICT") || out.stderr.contains("CONFLICT") { return "CONFLICT: Additional conflicts remain." }
        throw GitError.commandFailed(!out.stderr.isEmpty ? out.stderr : out.stdout)
    }

    // MARK: - Interactive Rebase

    public static func getInteractiveRebaseCommits(repoPath: String, ontoSha: String) async throws -> [RebaseCommitItem] {
        let out = try await GitRunner.run(repoPath: repoPath, args: ["rev-list", "--reverse", "--format=%x1e%H%x1f%h%x1f%s%x1f%b%x1f%an%x1f%at", "\(ontoSha)..HEAD"])
        return out.split(separator: "\u{1e}", omittingEmptySubsequences: true).compactMap { rec in
            let parts = String(rec).trimmingCharacters(in: .newlines).split(separator: "\u{1f}", omittingEmptySubsequences: false).map(String.init)
            guard parts.count >= 6 else { return nil }
            return RebaseCommitItem(
                sha: parts[0].trimmingCharacters(in: .whitespacesAndNewlines),
                shortSha: parts[1].trimmingCharacters(in: .whitespacesAndNewlines),
                subject: parts[2],
                body: parts[3].trimmingCharacters(in: .whitespacesAndNewlines),
                authorName: parts[4],
                authorTimestamp: Int64(parts[5].trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
            )
        }
    }

    public static func startInteractiveRebase(repoPath: String, ontoSha: String, steps: [RebaseStep], profile: ProfileConfig? = nil) async throws -> RebaseResult {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("openkraken-rebase-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        var todo = ""
        var messages: [String] = []
        for step in steps {
            todo += "\(step.action.rawValue) \(step.sha)\n"
            if (step.action == .reword || step.action == .squash), let msg = step.message?.trimmingCharacters(in: .whitespacesAndNewlines), !msg.isEmpty {
                messages.append(msg)
            }
        }
        let todoPath = tempDir.appendingPathComponent("todo.txt")
        try todo.write(to: todoPath, atomically: true, encoding: .utf8)
        let msgPath = tempDir.appendingPathComponent("messages.json")
        let msgData = try JSONEncoder().encode(messages)
        try msgData.write(to: msgPath)

        let exePath = Bundle.main.executablePath ?? CommandLine.arguments.first ?? "/Applications/OpenKraken.app/Contents/MacOS/OpenKraken"
        var env = ["GIT_SEQUENCE_EDITOR": "\"\(exePath)\" --git-seq-editor \"\(todoPath.path)\""]
        env["GIT_EDITOR"] = messages.isEmpty ? "true" : "\"\(exePath)\" --git-msg-editor \"\(msgPath.path)\""

        let out = try await GitRunner.runRaw(repoPath: repoPath, args: ["rebase", "-i", ontoSha], profile: profile, extraEnv: env)
        if out.exitCode == 0 {
            if out.stdout.contains("Stopped at") || out.stderr.contains("Stopped at") {
                return RebaseResult(status: "stopped", message: "Rebase stopped for editing. Stage changes and click Continue.")
            }
            return RebaseResult(status: "completed", message: "Interactive rebase completed successfully.")
        }
        if out.stdout.contains("CONFLICT") || out.stderr.contains("CONFLICT") {
            return RebaseResult(status: "conflicts", message: "Interactive rebase paused due to conflicts.")
        }
        if out.stdout.contains("Stopped at") || out.stderr.contains("Stopped at") {
            return RebaseResult(status: "stopped", message: "Rebase stopped for editing. Stage changes and click Continue.")
        }
        throw GitError.commandFailed(!out.stderr.isEmpty ? out.stderr : out.stdout)
    }

    public static func maybeHandleGitEditorCLI(_ args: [String]) -> Int32? {
        if args.count >= 4 && args[1] == "--git-seq-editor" {
            do {
                let content = try String(contentsOfFile: args[2], encoding: .utf8)
                try content.write(toFile: args[3], atomically: true, encoding: .utf8)
                return 0
            } catch {
                return 1
            }
        }
        if args.count >= 4 && args[1] == "--git-msg-editor" {
            if let data = FileManager.default.contents(atPath: args[2]),
               var queue = try? JSONDecoder().decode([String].self, from: data),
               !queue.isEmpty {
                let next = queue.removeFirst()
                if let updated = try? JSONEncoder().encode(queue) {
                    try? updated.write(to: URL(fileURLWithPath: args[2]))
                }
                do {
                    try next.write(toFile: args[3], atomically: true, encoding: .utf8)
                } catch {
                    return 1
                }
            }
            return 0
        }
        return nil
    }

    // MARK: - Worktrees, Submodules, LFS, GitFlow, Patches

    public static func listWorktrees(repoPath: String) async throws -> [WorktreeInfo] {
        let out = try await GitRunner.run(repoPath: repoPath, args: ["worktree", "list", "--porcelain"])
        var list: [WorktreeInfo] = []
        var cur: WorktreeInfo?
        for line in out.split(separator: "\n", omittingEmptySubsequences: false).map(String.init) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty {
                if let w = cur { list.append(w); cur = nil }
                continue
            }
            if trimmed.hasPrefix("worktree ") {
                if let w = cur { list.append(w) }
                cur = WorktreeInfo(path: String(trimmed.dropFirst(9)), headSha: "", branch: nil, isMain: list.isEmpty, isBare: false, isLocked: false, prunable: false)
            } else if var w = cur {
                if trimmed.hasPrefix("HEAD ") { w.headSha = String(trimmed.dropFirst(5)) }
                else if trimmed.hasPrefix("branch ") { w.branch = String(trimmed.dropFirst(7)).replacingOccurrences(of: "refs/heads/", with: "") }
                else if trimmed == "bare" { w.isBare = true }
                else if trimmed.hasPrefix("locked") { w.isLocked = true }
                else if trimmed.hasPrefix("prunable") { w.prunable = true }
                cur = w
            }
        }
        if let w = cur { list.append(w) }
        return list
    }

    public static func addWorktree(repoPath: String, path: String, branch: String, createNewBranch: Bool) async throws -> String {
        let args = createNewBranch ? ["worktree", "add", "-b", branch, path] : ["worktree", "add", path, branch]
        return try await GitRunner.run(repoPath: repoPath, args: args)
    }

    public static func removeWorktree(repoPath: String, path: String, force: Bool = false) async throws -> String {
        let args = force ? ["worktree", "remove", "--force", path] : ["worktree", "remove", path]
        return try await GitRunner.run(repoPath: repoPath, args: args)
    }

    public static func listSubmodules(repoPath: String) async -> [SubmoduleInfo] {
        guard let out = try? await GitRunner.runRaw(repoPath: repoPath, args: ["submodule", "status"]), out.exitCode == 0 else { return [] }
        return out.stdout.split(separator: "\n").compactMap { line in
            let s = String(line)
            guard s.count >= 42 else { return nil }
            let prefix = s.first ?? " "
            let parts = s.dropFirst().split(whereSeparator: \.isWhitespace).map(String.init)
            guard parts.count >= 2 else { return nil }
            let st = prefix == "-" ? "uninitialized" : (prefix == "+" ? "modified" : (prefix == "U" ? "conflict" : "clean"))
            let p = parts[1]
            let name = URL(fileURLWithPath: p).lastPathComponent
            return SubmoduleInfo(name: name, path: p, sha: parts[0], status: st, describe: parts.dropFirst(2).joined(separator: " "))
        }
    }

    public static func updateSubmodules(repoPath: String) async throws -> String {
        try await GitRunner.run(repoPath: repoPath, args: ["submodule", "update", "--init", "--recursive"])
    }

    public static func addSubmodule(repoPath: String, url: String, path: String) async throws -> String {
        try await GitRunner.run(repoPath: repoPath, args: ["submodule", "add", url, path])
    }

    public static func getLfsStatus(repoPath: String) async -> LfsStatus {
        let ver = try? await GitRunner.runRaw(repoPath: repoPath, args: ["lfs", "version"])
        let installed = ver?.exitCode == 0
        let version = installed ? (ver?.stdout.trimmingCharacters(in: .whitespacesAndNewlines) ?? "") : ""
        var patterns: [String] = []
        let attrsURL = URL(fileURLWithPath: repoPath).appendingPathComponent(".gitattributes")
        if let attrs = try? String(contentsOf: attrsURL, encoding: .utf8) {
            for line in attrs.split(separator: "\n") where line.contains("filter=lfs") {
                if let pat = line.split(whereSeparator: \.isWhitespace).first { patterns.append(String(pat)) }
            }
        }
        var files: [LfsFileEntry] = []
        if installed, let lsOut = try? await GitRunner.runRaw(repoPath: repoPath, args: ["lfs", "ls-files", "-l"]), lsOut.exitCode == 0 {
            for line in lsOut.stdout.split(separator: "\n") {
                let parts = line.split(separator: " ", maxSplits: 2).map(String.init)
                if parts.count == 3 {
                    files.append(LfsFileEntry(oid: parts[0], path: parts[2], downloaded: parts[1] == "*"))
                }
            }
        }
        return LfsStatus(installed: installed, version: version, trackedPatterns: patterns, files: files)
    }

    public static func lfsTrack(repoPath: String, pattern: String) async throws -> String {
        try await GitRunner.run(repoPath: repoPath, args: ["lfs", "track", pattern])
    }

    public static func lfsUntrack(repoPath: String, pattern: String) async throws -> String {
        try await GitRunner.run(repoPath: repoPath, args: ["lfs", "untrack", pattern])
    }

    public static func lfsPull(repoPath: String) async throws -> String {
        try await GitRunner.run(repoPath: repoPath, args: ["lfs", "pull"])
    }

    public static func lfsPush(repoPath: String) async throws -> String {
        try await GitRunner.run(repoPath: repoPath, args: ["lfs", "push", "--all", "origin"])
    }

    private static func readGitConfig(_ repoPath: String, _ key: String) async -> String? {
        guard let out = try? await GitRunner.runRaw(repoPath: repoPath, args: ["config", "--get", key]), out.exitCode == 0 else { return nil }
        let s = out.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        return s.isEmpty ? nil : s
    }

    public static func getGitFlowConfig(repoPath: String) async -> GitFlowConfig {
        let master = await readGitConfig(repoPath, "gitflow.branch.master")
        let develop = await readGitConfig(repoPath, "gitflow.branch.develop")
        return GitFlowConfig(
            initialized: master != nil && develop != nil,
            masterBranch: master ?? "main",
            developBranch: develop ?? "develop",
            featurePrefix: await readGitConfig(repoPath, "gitflow.prefix.feature") ?? "feature/",
            releasePrefix: await readGitConfig(repoPath, "gitflow.prefix.release") ?? "release/",
            hotfixPrefix: await readGitConfig(repoPath, "gitflow.prefix.hotfix") ?? "hotfix/",
            versionTagPrefix: await readGitConfig(repoPath, "gitflow.prefix.versiontag") ?? ""
        )
    }

    public static func initGitFlow(repoPath: String, cfg: GitFlowConfig, profile: ProfileConfig? = nil) async throws -> GitFlowConfig {
        _ = try await GitRunner.run(repoPath: repoPath, args: ["config", "gitflow.branch.master", cfg.masterBranch])
        _ = try await GitRunner.run(repoPath: repoPath, args: ["config", "gitflow.branch.develop", cfg.developBranch])
        _ = try await GitRunner.run(repoPath: repoPath, args: ["config", "gitflow.prefix.feature", cfg.featurePrefix])
        _ = try await GitRunner.run(repoPath: repoPath, args: ["config", "gitflow.prefix.release", cfg.releasePrefix])
        _ = try await GitRunner.run(repoPath: repoPath, args: ["config", "gitflow.prefix.hotfix", cfg.hotfixPrefix])
        _ = try await GitRunner.run(repoPath: repoPath, args: ["config", "gitflow.prefix.versiontag", cfg.versionTagPrefix])
        let devExists = (try? await GitRunner.runRaw(repoPath: repoPath, args: ["show-ref", "--verify", "--quiet", "refs/heads/\(cfg.developBranch)"]))?.exitCode == 0
        if !devExists {
            let masterExists = (try? await GitRunner.runRaw(repoPath: repoPath, args: ["show-ref", "--verify", "--quiet", "refs/heads/\(cfg.masterBranch)"]))?.exitCode == 0
            if masterExists {
                _ = try? await GitRunner.run(repoPath: repoPath, args: ["branch", cfg.developBranch, cfg.masterBranch], profile: profile)
            }
        }
        return await getGitFlowConfig(repoPath: repoPath)
    }

    public static func gitFlowStart(repoPath: String, kind: String, name: String) async throws -> String {
        let cfg = await getGitFlowConfig(repoPath: repoPath)
        guard cfg.initialized else { throw GitError.commandFailed("GitFlow is not initialized") }
        let (prefix, base): (String, String)
        switch kind {
        case "feature": (prefix, base) = (cfg.featurePrefix, cfg.developBranch)
        case "release": (prefix, base) = (cfg.releasePrefix, cfg.developBranch)
        case "hotfix": (prefix, base) = (cfg.hotfixPrefix, cfg.masterBranch)
        default: throw GitError.commandFailed("Unsupported GitFlow kind: \(kind)")
        }
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: prefix, with: "")
        let full = "\(prefix)\(clean)"
        _ = try await GitRunner.run(repoPath: repoPath, args: ["checkout", "-b", full, base])
        return full
    }

    public static func gitFlowFinish(repoPath: String, kind: String, name: String, profile: ProfileConfig? = nil) async throws -> String {
        let cfg = await getGitFlowConfig(repoPath: repoPath)
        guard cfg.initialized else { throw GitError.commandFailed("GitFlow is not initialized") }
        let prefix = kind == "feature" ? cfg.featurePrefix : (kind == "release" ? cfg.releasePrefix : cfg.hotfixPrefix)
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: prefix, with: "")
        let full = "\(prefix)\(clean)"
        if kind == "feature" {
            _ = try await GitRunner.run(repoPath: repoPath, args: ["checkout", cfg.developBranch])
            _ = try await GitRunner.run(repoPath: repoPath, args: ["merge", "--no-ff", full], profile: profile)
            _ = try await GitRunner.run(repoPath: repoPath, args: ["branch", "-d", full])
        } else {
            _ = try await GitRunner.run(repoPath: repoPath, args: ["checkout", cfg.masterBranch])
            _ = try await GitRunner.run(repoPath: repoPath, args: ["merge", "--no-ff", full], profile: profile)
            _ = try await GitRunner.run(repoPath: repoPath, args: ["tag", "-a", "\(cfg.versionTagPrefix)\(clean)", "-m", "\(kind) \(clean)"], profile: profile)
            _ = try await GitRunner.run(repoPath: repoPath, args: ["checkout", cfg.developBranch])
            _ = try await GitRunner.run(repoPath: repoPath, args: ["merge", "--no-ff", full], profile: profile)
            _ = try await GitRunner.run(repoPath: repoPath, args: ["branch", "-d", full])
        }
        return "Finished \(kind) \(clean)"
    }

    public static func createPatch(repoPath: String, source: String, target: String? = nil) async throws -> PatchBundle {
        let content: String
        switch source {
        case "staged": content = try await GitRunner.run(repoPath: repoPath, args: ["diff", "--cached", "--binary"])
        case "all": content = try await GitRunner.run(repoPath: repoPath, args: ["diff", "HEAD", "--binary"])
        case "commit":
            guard let sha = target else { throw GitError.commandFailed("Commit SHA required") }
            content = try await GitRunner.run(repoPath: repoPath, args: ["format-patch", "-1", "--stdout", sha])
        default: content = try await GitRunner.run(repoPath: repoPath, args: ["diff", "--binary"])
        }
        let fileCount = content.split(separator: "\n").filter { $0.hasPrefix("diff --git ") }.count
        return PatchBundle(content: content, fileCount: fileCount, summary: "\(fileCount) file(s) changed, \(content.count) bytes")
    }

    public static func applyPatch(repoPath: String, patchContent: String, threeWay: Bool) async throws -> String {
        guard !patchContent.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw GitError.commandFailed("Patch content is empty")
        }
        var args = ["apply", "--whitespace=nowarn"]
        if threeWay { args.append("--3way") }
        _ = try await GitRunner.run(repoPath: repoPath, args: args, stdinData: patchContent)
        return "Patch applied successfully"
    }

    public static func applyProfileToRepo(repoPath: String, profile: ProfileConfig) async throws {
        let name = profile.gitName.trimmingCharacters(in: .whitespacesAndNewlines)
        let email = profile.gitEmail.trimmingCharacters(in: .whitespacesAndNewlines)
        let key = profile.gpgKeyId.trimmingCharacters(in: .whitespacesAndNewlines)
        if !name.isEmpty { _ = try await GitRunner.run(repoPath: repoPath, args: ["config", "user.name", name]) }
        if !email.isEmpty { _ = try await GitRunner.run(repoPath: repoPath, args: ["config", "user.email", email]) }
        if !key.isEmpty { _ = try await GitRunner.run(repoPath: repoPath, args: ["config", "user.signingkey", key]) }
        _ = try await GitRunner.run(repoPath: repoPath, args: ["config", "commit.gpgsign", profile.signCommits ? "true" : "false"])
    }

    public static func summarizeRepoForWorkspace(repoPath: String) async -> WorkspaceRepoSummary {
        let name = URL(fileURLWithPath: repoPath).lastPathComponent
        guard FileManager.default.fileExists(atPath: repoPath) else {
            return WorkspaceRepoSummary(path: repoPath, name: name, branch: nil, dirtyCount: 0, ahead: 0, behind: 0, stashCount: 0, isValid: false)
        }
        do {
            let st = try await getRepoStatus(repoPath: repoPath)
            let stashes = (try? await listStashes(repoPath: repoPath)) ?? []
            return WorkspaceRepoSummary(path: repoPath, name: name, branch: st.headBranch, dirtyCount: st.dirtyCount, ahead: st.ahead, behind: st.behind, stashCount: stashes.count, isValid: true)
        } catch {
            return WorkspaceRepoSummary(path: repoPath, name: name, branch: nil, dirtyCount: 0, ahead: 0, behind: 0, stashCount: 0, isValid: false)
        }
    }
}

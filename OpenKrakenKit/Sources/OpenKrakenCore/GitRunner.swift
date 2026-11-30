import Foundation

public struct GitOutput: Sendable {
    public let stdout: String
    public let stderr: String
    public let exitCode: Int32
}

public enum GitError: LocalizedError, Sendable {
    case commandFailed(String)

    public var errorDescription: String? {
        switch self {
        case .commandFailed(let msg): return msg
        }
    }
}

public enum GitRunner {
    private static let skipDirs: Set<String> = [
        "node_modules", "target", "dist", "build", ".git", ".hg", ".svn",
        ".venv", "venv", "__pycache__", "vendor", ".next", ".nuxt", ".cache",
        "out", "obj", ".build", "deriveddata", ".swiftpm"
    ]

    public static func resolveExecutable(_ name: String) -> String {
        let candidates = [
            "/opt/homebrew/bin/\(name)",
            "/usr/local/bin/\(name)",
            "/usr/bin/\(name)",
            "/bin/\(name)",
        ]
        for path in candidates where FileManager.default.isExecutableFile(atPath: path) {
            return path
        }
        return "/usr/bin/\(name)"
    }

    public static func runRaw(
        executable: String = resolveExecutable("git"),
        repoPath: String? = nil,
        args: [String],
        profile: ProfileConfig? = nil,
        extraEnv: [String: String] = [:],
        stdinData: String? = nil
    ) async throws -> GitOutput {
        try await Task.detached(priority: .userInitiated) {
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: executable)
            proc.arguments = args
            if let repoPath, !repoPath.isEmpty {
                proc.currentDirectoryURL = URL(fileURLWithPath: repoPath)
            }

            var env = ProcessInfo.processInfo.environment
            env["GIT_TERMINAL_PROMPT"] = "0"
            env["LC_ALL"] = "C"
            if let p = profile {
                let gName = p.gitName.trimmingCharacters(in: .whitespacesAndNewlines)
                let gEmail = p.gitEmail.trimmingCharacters(in: .whitespacesAndNewlines)
                let sshKey = p.sshKeyPath.trimmingCharacters(in: .whitespacesAndNewlines)
                if !gName.isEmpty {
                    env["GIT_AUTHOR_NAME"] = gName
                    env["GIT_COMMITTER_NAME"] = gName
                }
                if !gEmail.isEmpty {
                    env["GIT_AUTHOR_EMAIL"] = gEmail
                    env["GIT_COMMITTER_EMAIL"] = gEmail
                }
                if !sshKey.isEmpty {
                    env["GIT_SSH_COMMAND"] = "ssh -i \"\(sshKey)\" -o IdentitiesOnly=yes"
                }
            }
            for (k, v) in extraEnv {
                env[k] = v
            }
            proc.environment = env

            let outPipe = Pipe()
            let errPipe = Pipe()
            proc.standardOutput = outPipe
            proc.standardError = errPipe

            if let stdinData {
                let inPipe = Pipe()
                proc.standardInput = inPipe
                try proc.run()
                if let data = stdinData.data(using: .utf8) {
                    inPipe.fileHandleForWriting.write(data)
                }
                try? inPipe.fileHandleForWriting.close()
            } else {
                try proc.run()
            }

            let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
            let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()

            return GitOutput(
                stdout: String(data: outData, encoding: .utf8) ?? "",
                stderr: String(data: errData, encoding: .utf8) ?? "",
                exitCode: proc.terminationStatus
            )
        }.value
    }

    @discardableResult
    public static func run(
        repoPath: String,
        args: [String],
        profile: ProfileConfig? = nil,
        extraEnv: [String: String] = [:],
        stdinData: String? = nil
    ) async throws -> String {
        let out = try await runRaw(
            repoPath: repoPath,
            args: args,
            profile: profile,
            extraEnv: extraEnv,
            stdinData: stdinData
        )
        if out.exitCode == 0 {
            return out.stdout
        }
        let err = out.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
        let std = out.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        throw GitError.commandFailed(!err.isEmpty ? err : (!std.isEmpty ? std : "git exited with \(out.exitCode)"))
    }

    public static func findRepoRoot(path: String) async throws -> String {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isDir) else {
            throw GitError.commandFailed("Path does not exist: \(path)")
        }
        let dirPath = isDir.boolValue ? path : URL(fileURLWithPath: path).deletingLastPathComponent().path
        let out = try await run(repoPath: dirPath, args: ["rev-parse", "--show-toplevel"])
        let root = out.trimmingCharacters(in: .whitespacesAndNewlines)
        if root.isEmpty {
            throw GitError.commandFailed("Not a Git repository")
        }
        return root
    }

    public static func initRepo(path: String, initialBranch: String? = nil) async throws -> String {
        try FileManager.default.createDirectory(atPath: path, withIntermediateDirectories: true)
        var args = ["init"]
        if let b = initialBranch?.trimmingCharacters(in: .whitespacesAndNewlines), !b.isEmpty {
            args.append(contentsOf: ["-b", b])
        }
        _ = try await run(repoPath: path, args: args)
        return try await findRepoRoot(path: path)
    }

    public static func cloneRepo(url: String, destination: String, profile: ProfileConfig? = nil) async throws -> String {
        let out = try await runRaw(repoPath: nil, args: ["clone", url, destination], profile: profile)
        if out.exitCode == 0 {
            return try await findRepoRoot(path: destination)
        }
        let msg = out.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
        throw GitError.commandFailed(msg.isEmpty ? "Clone failed (\(out.exitCode))" : msg)
    }

    public static func discoverGitRepos(rootPath: String, maxDepth: Int = 5) async throws -> [DiscoveredRepo] {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: rootPath, isDirectory: &isDir), isDir.boolValue else {
            throw GitError.commandFailed("Directory does not exist: \(rootPath)")
        }

        let clampedDepth = max(1, min(10, maxDepth))
        let rootURL = URL(fileURLWithPath: rootPath).standardizedFileURL.resolvingSymlinksInPath()

        let candidates: [(abs: String, rel: String)] = await Task.detached(priority: .userInitiated) {
            var found: [(String, String)] = []
            func walk(dir: URL, depth: Int) {
                if found.count >= 200 { return }
                let gitMarker = dir.appendingPathComponent(".git")
                if FileManager.default.fileExists(atPath: gitMarker.path) {
                    let abs = dir.path
                    let rel: String
                    if abs == rootURL.path {
                        rel = dir.lastPathComponent
                    } else if abs.hasPrefix(rootURL.path + "/") {
                        rel = String(abs.dropFirst(rootURL.path.count + 1))
                    } else {
                        rel = dir.lastPathComponent
                    }
                    found.append((abs, rel))
                    return
                }
                if depth >= clampedDepth { return }

                guard let children = try? FileManager.default.contentsOfDirectory(
                    at: dir,
                    includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey],
                    options: [.skipsPackageDescendants]
                ) else { return }

                let sorted = children.sorted { $0.lastPathComponent.lowercased() < $1.lastPathComponent.lowercased() }
                for child in sorted {
                    if found.count >= 200 { break }
                    let values = try? child.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
                    guard values?.isDirectory == true, values?.isSymbolicLink != true else { continue }
                    if skipDirs.contains(child.lastPathComponent.lowercased()) { continue }
                    walk(dir: child, depth: depth + 1)
                }
            }
            walk(dir: rootURL, depth: 0)
            return found
        }.value

        var results: [DiscoveredRepo] = []
        for item in candidates {
            let summary = await GitService.summarizeRepoForWorkspace(repoPath: item.abs)
            results.append(
                DiscoveredRepo(
                    path: item.abs,
                    relativePath: item.rel,
                    name: summary.name,
                    branch: summary.branch,
                    dirtyCount: summary.dirtyCount
                )
            )
        }
        results.sort { $0.relativePath.lowercased() < $1.relativePath.lowercased() }
        return results
    }
}

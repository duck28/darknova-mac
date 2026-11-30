import Foundation

public enum ForgeService {
    public static func parseForgeRemote(remoteName: String, url: String) -> ForgeRemoteInfo? {
        var trimmed = url.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasSuffix(".git") { trimmed = String(trimmed.dropLast(4)) }

        let host: String
        let pathPart: String
        if trimmed.hasPrefix("git@") {
            let afterAt = String(trimmed.dropFirst(4))
            let parts = afterAt.split(separator: ":", maxSplits: 1).map(String.init)
            guard parts.count == 2 else { return nil }
            (host, pathPart) = (parts[0], parts[1])
        } else if let idx = trimmed.range(of: "://") {
            var rest = String(trimmed[idx.upperBound...])
            if let atIdx = rest.lastIndex(of: "@") { rest = String(rest[rest.index(after: atIdx)...]) }
            let parts = rest.split(separator: "/", maxSplits: 1).map(String.init)
            guard parts.count == 2 else { return nil }
            host = parts[0].split(separator: ":").first.map(String.init) ?? parts[0]
            pathPart = parts[1]
        } else {
            return nil
        }

        let segs = pathPart.trimmingCharacters(in: CharacterSet(charactersIn: "/")).split(separator: "/").map(String.init)
        guard segs.count >= 2 else { return nil }
        let owner = segs.dropLast().joined(separator: "/")
        let repo = segs.last!
        let lower = host.lowercased()
        let provider: ForgeProvider = lower.contains("github") ? .github : (lower.contains("gitlab") ? .gitlab : .gitea)
        return ForgeRemoteInfo(provider: provider, host: host, owner: owner, repo: repo, remoteName: remoteName)
    }

    public static func detectRepoForge(repoPath: String) async -> ForgeRemoteInfo? {
        guard let remotes = try? await GitService.listRemotes(repoPath: repoPath) else { return nil }
        guard let pref = remotes.first(where: { $0.name == "origin" }) ?? remotes.first else { return nil }
        return parseForgeRemote(remoteName: pref.name, url: pref.fetchUrl)
    }

    public static func detectGhCliToken() async throws -> String {
        let ghPath = GitRunner.resolveExecutable("gh")
        let out = try await GitRunner.runRaw(executable: ghPath, args: ["auth", "token"])
        guard out.exitCode == 0 else {
            throw GitError.commandFailed(out.stderr.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        let tok = out.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !tok.isEmpty else { throw GitError.commandFailed("gh CLI returned an empty token") }
        return tok
    }

    private static func findAccount(for forge: ForgeRemoteInfo, in accounts: [ForgeAccount]) -> ForgeAccount? {
        accounts.first(where: {
            $0.provider == forge.provider &&
            ($0.host.isEmpty || $0.host.caseInsensitiveCompare(forge.host) == .orderedSame)
        }) ?? accounts.first(where: { $0.provider == forge.provider })
    }

    public static func listPullRequests(repoPath: String, accounts: [ForgeAccount]) async throws -> [ForgePullRequest] {
        guard let forge = await detectRepoForge(repoPath: repoPath) else {
            throw GitError.commandFailed("No supported GitHub/GitLab/Gitea remote found")
        }
        let token = findAccount(for: forge, in: accounts)?.token ?? ""
        let repoName = URL(fileURLWithPath: repoPath).lastPathComponent

        let urlStr: String
        switch forge.provider {
        case .github:
            let base = forge.host.caseInsensitiveCompare("github.com") == .orderedSame ? "https://api.github.com" : "https://\(forge.host)/api/v3"
            urlStr = "\(base)/repos/\(forge.owner)/\(forge.repo)/pulls?state=open&per_page=30"
        case .gitlab:
            let proj = "\(forge.owner)/\(forge.repo)".addingPercentEncoding(withAllowedCharacters: .urlHostAllowed) ?? ""
            urlStr = "https://\(forge.host)/api/v4/projects/\(proj)/merge_requests?state=opened&per_page=30"
        case .gitea:
            urlStr = "https://\(forge.host)/api/v1/repos/\(forge.owner)/\(forge.repo)/pulls?state=open&limit=30"
        }

        var req = URLRequest(url: URL(string: urlStr)!)
        req.setValue("OpenKraken", forHTTPHeaderField: "User-Agent")
        if !token.isEmpty {
            switch forge.provider {
            case .github: req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            case .gitlab: req.setValue(token, forHTTPHeaderField: "PRIVATE-TOKEN")
            case .gitea: req.setValue("token \(token)", forHTTPHeaderField: "Authorization")
            }
        }
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw GitError.commandFailed("Forge PRs API HTTP \(http.statusCode)")
        }
        let arr = (try? JSONSerialization.jsonObject(with: data) as? [[String: Any]]) ?? []
        return arr.map { v in
            let id = (v["id"] as? NSNumber)?.uint64Value ?? 0
            let number = ((v["number"] ?? v["iid"]) as? NSNumber)?.uint64Value ?? 0
            let title = v["title"] as? String ?? ""
            let state = v["state"] as? String ?? "open"
            let author = ((v["user"] as? [String: Any])?["login"] as? String)
                ?? ((v["author"] as? [String: Any])?["username"] as? String) ?? ""
            let src = ((v["head"] as? [String: Any])?["ref"] as? String) ?? (v["source_branch"] as? String) ?? ""
            let dst = ((v["base"] as? [String: Any])?["ref"] as? String) ?? (v["target_branch"] as? String) ?? ""
            let html = (v["html_url"] as? String) ?? (v["web_url"] as? String) ?? ""
            return ForgePullRequest(
                id: id, number: number, title: title, state: state, author: author,
                sourceBranch: src, targetBranch: dst, url: html,
                isDraft: (v["draft"] as? Bool) ?? false,
                updatedAt: v["updated_at"] as? String ?? "",
                repoName: repoName, repoPath: repoPath, provider: forge.provider.rawValue
            )
        }
    }

    public static func listIssues(repoPath: String, accounts: [ForgeAccount]) async throws -> [ForgeIssue] {
        guard let forge = await detectRepoForge(repoPath: repoPath) else { return [] }
        let token = findAccount(for: forge, in: accounts)?.token ?? ""
        let repoName = URL(fileURLWithPath: repoPath).lastPathComponent
        let urlStr: String
        switch forge.provider {
        case .github:
            let base = forge.host.caseInsensitiveCompare("github.com") == .orderedSame ? "https://api.github.com" : "https://\(forge.host)/api/v3"
            urlStr = "\(base)/repos/\(forge.owner)/\(forge.repo)/issues?state=open&per_page=30"
        case .gitlab:
            let proj = "\(forge.owner)/\(forge.repo)".addingPercentEncoding(withAllowedCharacters: .urlHostAllowed) ?? ""
            urlStr = "https://\(forge.host)/api/v4/projects/\(proj)/issues?state=opened&per_page=30"
        case .gitea:
            urlStr = "https://\(forge.host)/api/v1/repos/\(forge.owner)/\(forge.repo)/issues?state=open&type=issues&limit=30"
        }
        var req = URLRequest(url: URL(string: urlStr)!)
        req.setValue("OpenKraken", forHTTPHeaderField: "User-Agent")
        if !token.isEmpty {
            switch forge.provider {
            case .github: req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            case .gitlab: req.setValue(token, forHTTPHeaderField: "PRIVATE-TOKEN")
            case .gitea: req.setValue("token \(token)", forHTTPHeaderField: "Authorization")
            }
        }
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) { return [] }
        let arr = (try? JSONSerialization.jsonObject(with: data) as? [[String: Any]]) ?? []
        return arr.compactMap { v in
            if v["pull_request"] != nil { return nil }
            let labels = (v["labels"] as? [Any])?.compactMap { ($0 as? [String: Any])?["name"] as? String ?? ($0 as? String) } ?? []
            return ForgeIssue(
                id: (v["id"] as? NSNumber)?.uint64Value ?? 0,
                number: ((v["number"] ?? v["iid"]) as? NSNumber)?.uint64Value ?? 0,
                title: v["title"] as? String ?? "",
                state: v["state"] as? String ?? "open",
                author: ((v["user"] as? [String: Any])?["login"] as? String) ?? ((v["author"] as? [String: Any])?["username"] as? String) ?? "",
                labels: labels,
                url: (v["html_url"] as? String) ?? (v["web_url"] as? String) ?? "",
                updatedAt: v["updated_at"] as? String ?? "",
                repoName: repoName, repoPath: repoPath, provider: forge.provider.rawValue
            )
        }
    }

    public static func createPullRequest(
        repoPath: String,
        accounts: [ForgeAccount],
        title: String,
        body: String,
        head: String,
        base: String,
        draft: Bool
    ) async throws -> ForgePullRequest {
        guard let forge = await detectRepoForge(repoPath: repoPath) else {
            throw GitError.commandFailed("No supported remote found")
        }
        guard let account = findAccount(for: forge, in: accounts) else {
            throw GitError.commandFailed("No \(forge.provider.rawValue) account configured in Settings")
        }
        let repoName = URL(fileURLWithPath: repoPath).lastPathComponent
        let apiBase = forge.host.caseInsensitiveCompare("github.com") == .orderedSame ? "https://api.github.com" : "https://\(forge.host)/api/v3"
        let urlStr = "\(apiBase)/repos/\(forge.owner)/\(forge.repo)/pulls"
        var req = URLRequest(url: URL(string: urlStr)!)
        req.httpMethod = "POST"
        req.setValue("OpenKraken", forHTTPHeaderField: "User-Agent")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer \(account.token)", forHTTPHeaderField: "Authorization")
        req.httpBody = try JSONSerialization.data(withJSONObject: ["title": title, "body": body, "head": head, "base": base, "draft": draft])

        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw GitError.commandFailed("Failed creating PR: HTTP \(http.statusCode)")
        }
        let v = (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
        return ForgePullRequest(
            id: (v["id"] as? NSNumber)?.uint64Value ?? 0,
            number: (v["number"] as? NSNumber)?.uint64Value ?? 0,
            title: v["title"] as? String ?? title,
            state: v["state"] as? String ?? "open",
            author: (v["user"] as? [String: Any])?["login"] as? String ?? "",
            sourceBranch: head, targetBranch: base,
            url: v["html_url"] as? String ?? "",
            isDraft: draft,
            updatedAt: v["updated_at"] as? String ?? "",
            repoName: repoName, repoPath: repoPath, provider: forge.provider.rawValue
        )
    }

    public static func checkoutPullRequest(repoPath: String, prNumber: UInt64, sourceBranch: String) async throws -> String {
        let local = sourceBranch.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "pr-\(prNumber)" : sourceBranch
        if (try? await GitRunner.run(repoPath: repoPath, args: ["fetch", "origin", "pull/\(prNumber)/head:\(local)"])) != nil {
            return try await GitRunner.run(repoPath: repoPath, args: ["checkout", local])
        }
        _ = try await GitRunner.run(repoPath: repoPath, args: ["fetch", "origin"])
        return try await GitRunner.run(repoPath: repoPath, args: ["checkout", "-B", local, "origin/\(local)"])
    }

    public static func getLaunchpadSummary(repoPaths: [String], accounts: [ForgeAccount]) async -> LaunchpadData {
        var prs: [ForgePullRequest] = []
        var issues: [ForgeIssue] = []
        var wip: [WorkspaceRepoSummary] = []
        var errors: [String] = []
        for p in repoPaths {
            let summary = await GitService.summarizeRepoForWorkspace(repoPath: p)
            if summary.isValid {
                if summary.dirtyCount > 0 || summary.ahead > 0 || summary.behind > 0 { wip.append(summary) }
                do { prs.append(contentsOf: try await listPullRequests(repoPath: p, accounts: accounts)) }
                catch { errors.append("\(p): \(error.localizedDescription)") }
                if let iss = try? await listIssues(repoPath: p, accounts: accounts) { issues.append(contentsOf: iss) }
            }
        }
        return LaunchpadData(pullRequests: prs, issues: issues, wipRepos: wip, errors: errors)
    }

    public static func sharePatchGist(token: String, description: String, filename: String, content: String, isPublic: Bool) async throws -> GistShareResult {
        guard !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw GitError.commandFailed("A GitHub token is required to share a patch as a Gist")
        }
        var req = URLRequest(url: URL(string: "https://api.github.com/gists")!)
        req.httpMethod = "POST"
        req.setValue("OpenKraken", forHTTPHeaderField: "User-Agent")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.httpBody = try JSONSerialization.data(withJSONObject: [
            "description": description.isEmpty ? "OpenKraken Patch" : description,
            "public": isPublic,
            "files": [filename: ["content": content]]
        ])
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw GitError.commandFailed("GitHub Gist API HTTP \(http.statusCode)")
        }
        let v = (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
        let html = v["html_url"] as? String ?? ""
        let id = v["id"] as? String ?? ""
        let raw = ((v["files"] as? [String: Any])?[filename] as? [String: Any])?["raw_url"] as? String ?? html
        return GistShareResult(url: html, rawUrl: raw, id: id)
    }
}

public enum AiCommitService {
    public static func generateCommitMessage(repoPath: String, ai: AiConfig) async throws -> GeneratedCommitMessage {
        let staged = (try? await GitRunner.runRaw(repoPath: repoPath, args: ["diff", "--cached"]))?.stdout ?? ""
        let diffText = !staged.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? staged
            : ((try? await GitRunner.runRaw(repoPath: repoPath, args: ["diff"]))?.stdout ?? "")
        guard !diffText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw GitError.commandFailed("No staged or unstaged diff available to summarize")
        }
        let raw = try await callAi(ai: ai, prompt: "Generate a commit message for this git diff:\n\n\(String(diffText.prefix(16000)))")
        return parseAiResponse(raw)
    }

    public static func testConnection(ai: AiConfig) async throws -> String {
        let raw = try await callAi(ai: ai, prompt: "Reply with JSON: {\"title\": \"chore: connection ok\", \"body\": \"Verified\"}")
        let parsed = parseAiResponse(raw)
        return "Connected! Sample: \(parsed.title)"
    }

    private static func parseAiResponse(_ raw: String) -> GeneratedCommitMessage {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let s = trimmed.firstIndex(of: "{"), let e = trimmed.lastIndex(of: "}") {
            let sub = String(trimmed[s...e])
            if let data = sub.data(using: .utf8),
               let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let title = (obj["title"] as? String ?? obj["summary"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
               !title.isEmpty {
                let body = (obj["body"] as? String ?? obj["description"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                return GeneratedCommitMessage(title: title, body: body)
            }
        }
        let lines = trimmed.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        let title = String((lines.first ?? "chore: update files").prefix(72))
        let body = lines.dropFirst().joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        return GeneratedCommitMessage(title: title, body: body)
    }

    private static func callAi(ai: AiConfig, prompt: String) async throws -> String {
        let base = ai.baseUrl.trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
        let urlStr: String
        var bodyObj: [String: Any]
        var headers: [String: String] = ["Content-Type": "application/json"]

        switch ai.provider {
        case .ollama:
            urlStr = "\(base.isEmpty ? "http://localhost:11434" : base)/api/chat"
            bodyObj = ["model": ai.model, "stream": false, "messages": [["role": "system", "content": ai.systemPrompt], ["role": "user", "content": prompt]]]
        case .anthropic:
            urlStr = "\(base.isEmpty ? "https://api.anthropic.com" : base)/v1/messages"
            headers["x-api-key"] = ai.apiKey
            headers["anthropic-version"] = "2023-06-01"
            bodyObj = ["model": ai.model, "max_tokens": 512, "system": ai.systemPrompt, "messages": [["role": "user", "content": prompt]]]
        case .gemini:
            let b = base.isEmpty ? "https://generativelanguage.googleapis.com" : base
            urlStr = "\(b)/v1beta/models/\(ai.model):generateContent?key=\(ai.apiKey)"
            bodyObj = ["systemInstruction": ["parts": [["text": ai.systemPrompt]]], "contents": [["parts": [["text": prompt]]]]]
        case .openai, .custom:
            let b = base.isEmpty ? "https://api.openai.com/v1" : base
            urlStr = b.hasSuffix("/v1") ? "\(b)/chat/completions" : "\(b)/v1/chat/completions"
            if !ai.apiKey.isEmpty { headers["Authorization"] = "Bearer \(ai.apiKey)" }
            bodyObj = ["model": ai.model, "messages": [["role": "system", "content": ai.systemPrompt], ["role": "user", "content": prompt]]]
        }

        var req = URLRequest(url: URL(string: urlStr)!)
        req.httpMethod = "POST"
        for (k, v) in headers { req.setValue(v, forHTTPHeaderField: k) }
        req.httpBody = try JSONSerialization.data(withJSONObject: bodyObj)

        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw GitError.commandFailed("AI provider HTTP \(http.statusCode)")
        }
        let val = (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
        switch ai.provider {
        case .ollama: return (val["message"] as? [String: Any])?["content"] as? String ?? ""
        case .anthropic: return ((val["content"] as? [[String: Any]])?.first)?["text"] as? String ?? ""
        case .gemini:
            let cands = val["candidates"] as? [[String: Any]]
            let parts = (cands?.first?["content"] as? [String: Any])?["parts"] as? [[String: Any]]
            return parts?.first?["text"] as? String ?? ""
        case .openai, .custom:
            let choices = val["choices"] as? [[String: Any]]
            return (choices?.first?["message"] as? [String: Any])?["content"] as? String ?? ""
        }
    }
}

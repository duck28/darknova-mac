import Foundation

public struct RefLabel: Codable, Hashable, Identifiable, Sendable {
    public var id: String { "\(kind):\(fullName)" }
    public var name: String
    public var fullName: String
    public var kind: String // "local" | "remote" | "head" | "tag" | "stash"
    public var isHead: Bool
    public var remote: String?

    public init(name: String, fullName: String, kind: String, isHead: Bool, remote: String? = nil) {
        self.name = name
        self.fullName = fullName
        self.kind = kind
        self.isHead = isHead
        self.remote = remote
    }
}

public struct CommitInfo: Codable, Hashable, Identifiable, Sendable {
    public var id: String { sha }
    public var sha: String
    public var shortSha: String
    public var parents: [String]
    public var authorName: String
    public var authorEmail: String
    public var authorTimestamp: Int64
    public var committerName: String
    public var committerEmail: String
    public var committerTimestamp: Int64
    public var subject: String
    public var body: String
    public var refs: [RefLabel]
    public var gpgStatus: String
    public var gpgSigner: String
    public var isStash: Bool
    public var stashIndex: Int?

    public init(
        sha: String,
        shortSha: String,
        parents: [String],
        authorName: String,
        authorEmail: String,
        authorTimestamp: Int64,
        committerName: String,
        committerEmail: String,
        committerTimestamp: Int64,
        subject: String,
        body: String,
        refs: [RefLabel],
        gpgStatus: String,
        gpgSigner: String,
        isStash: Bool = false,
        stashIndex: Int? = nil
    ) {
        self.sha = sha
        self.shortSha = shortSha
        self.parents = parents
        self.authorName = authorName
        self.authorEmail = authorEmail
        self.authorTimestamp = authorTimestamp
        self.committerName = committerName
        self.committerEmail = committerEmail
        self.committerTimestamp = committerTimestamp
        self.subject = subject
        self.body = body
        self.refs = refs
        self.gpgStatus = gpgStatus
        self.gpgSigner = gpgSigner
        self.isStash = isStash
        self.stashIndex = stashIndex
    }
}

public struct CommitFileChange: Codable, Hashable, Identifiable, Sendable {
    public var id: String { path }
    public var path: String
    public var oldPath: String?
    public var status: String
    public var additions: Int
    public var deletions: Int
}

public struct FileStatusEntry: Codable, Hashable, Identifiable, Sendable {
    public var id: String { "\(statusLabel):\(path)" }
    public var path: String
    public var oldPath: String?
    public var indexStatus: String
    public var worktreeStatus: String
    public var statusLabel: String
}

public struct RepoOperationState: Codable, Hashable, Sendable {
    public var kind: String // "none" | "merge" | "rebase" | "cherry-pick" | "revert" | "bisect"
    public var ontoOrHead: String?

    public static let none = RepoOperationState(kind: "none", ontoOrHead: nil)
}

public struct RepoStatus: Codable, Hashable, Sendable {
    public var repoPath: String
    public var headBranch: String?
    public var headSha: String?
    public var detached: Bool
    public var upstream: String?
    public var ahead: Int
    public var behind: Int
    public var staged: [FileStatusEntry]
    public var unstaged: [FileStatusEntry]
    public var untracked: [FileStatusEntry]
    public var conflicted: [FileStatusEntry]
    public var operation: RepoOperationState

    public var dirtyCount: Int {
        staged.count + unstaged.count + untracked.count + conflicted.count
    }
}

public struct DiffLine: Codable, Hashable, Identifiable, Sendable {
    public var id: String { "\(kind)-\(oldLine ?? -1)-\(newLine ?? -1)-\(content.hashValue)" }
    public var kind: String // "context" | "add" | "del" | "meta"
    public var oldLine: Int?
    public var newLine: Int?
    public var content: String
}

public struct DiffHunk: Codable, Hashable, Identifiable, Sendable {
    public var id: Int { index }
    public var index: Int
    public var header: String
    public var oldStart: Int
    public var oldLines: Int
    public var newStart: Int
    public var newLines: Int
    public var lines: [DiffLine]
}

public struct FileDiff: Codable, Hashable, Sendable {
    public var path: String
    public var oldPath: String?
    public var isBinary: Bool
    public var hunks: [DiffHunk]
}

public struct BranchInfo: Codable, Hashable, Identifiable, Sendable {
    public var id: String { fullName }
    public var name: String
    public var fullName: String
    public var isRemote: Bool
    public var remoteName: String?
    public var isHead: Bool
    public var sha: String
    public var upstream: String?
    public var ahead: Int
    public var behind: Int
    public var lastCommitSubject: String
}

public struct RemoteInfo: Codable, Hashable, Identifiable, Sendable {
    public var id: String { name }
    public var name: String
    public var fetchUrl: String
    public var pushUrl: String
}

public struct TagInfo: Codable, Hashable, Identifiable, Sendable {
    public var id: String { name }
    public var name: String
    public var sha: String
    public var message: String
    public var tagger: String
    public var dateTimestamp: Int64
}

public struct StashEntry: Codable, Hashable, Identifiable, Sendable {
    public var id: Int { index }
    public var index: Int
    public var name: String
    public var sha: String
    public var branch: String
    public var message: String
    public var timestamp: Int64
}

public struct WorktreeInfo: Codable, Hashable, Identifiable, Sendable {
    public var id: String { path }
    public var path: String
    public var headSha: String
    public var branch: String?
    public var isMain: Bool
    public var isBare: Bool
    public var isLocked: Bool
    public var prunable: Bool
}

public struct SubmoduleInfo: Codable, Hashable, Identifiable, Sendable {
    public var id: String { path }
    public var name: String
    public var path: String
    public var sha: String
    public var status: String
    public var describe: String
}

public struct LfsFileEntry: Codable, Hashable, Identifiable, Sendable {
    public var id: String { "\(oid)-\(path)" }
    public var oid: String
    public var path: String
    public var downloaded: Bool
}

public struct LfsStatus: Codable, Hashable, Sendable {
    public var installed: Bool
    public var version: String
    public var trackedPatterns: [String]
    public var files: [LfsFileEntry]
}

public struct GitFlowConfig: Codable, Hashable, Sendable {
    public var initialized: Bool
    public var masterBranch: String
    public var developBranch: String
    public var featurePrefix: String
    public var releasePrefix: String
    public var hotfixPrefix: String
    public var versionTagPrefix: String

    public init(
        initialized: Bool = false,
        masterBranch: String = "main",
        developBranch: String = "develop",
        featurePrefix: String = "feature/",
        releasePrefix: String = "release/",
        hotfixPrefix: String = "hotfix/",
        versionTagPrefix: String = "v"
    ) {
        self.initialized = initialized
        self.masterBranch = masterBranch
        self.developBranch = developBranch
        self.featurePrefix = featurePrefix
        self.releasePrefix = releasePrefix
        self.hotfixPrefix = hotfixPrefix
        self.versionTagPrefix = versionTagPrefix
    }
}

public struct ConflictBlock: Codable, Hashable, Identifiable, Sendable {
    public var id: Int { index }
    public var index: Int
    public var startLine: Int
    public var endLine: Int
    public var oursLabel: String
    public var theirsLabel: String
    public var oursLines: [String]
    public var baseLines: [String]
    public var theirsLines: [String]
}

public struct ConflictFileData: Codable, Hashable, Sendable {
    public var path: String
    public var workingContent: String
    public var baseContent: String
    public var oursContent: String
    public var theirsContent: String
    public var oursLabel: String
    public var theirsLabel: String
    public var blocks: [ConflictBlock]
}

public struct RebaseCommitItem: Codable, Hashable, Identifiable, Sendable {
    public var id: String { sha }
    public var sha: String
    public var shortSha: String
    public var subject: String
    public var body: String
    public var authorName: String
    public var authorTimestamp: Int64
}

public enum RebaseActionKind: String, Codable, CaseIterable, Sendable {
    case pick, reword, edit, squash, fixup, drop
}

public struct RebaseStep: Codable, Hashable, Sendable {
    public var action: RebaseActionKind
    public var sha: String
    public var message: String?

    public init(action: RebaseActionKind, sha: String, message: String? = nil) {
        self.action = action
        self.sha = sha
        self.message = message
    }
}

public struct RebaseResult: Codable, Hashable, Sendable {
    public var status: String // "completed" | "conflicts" | "stopped"
    public var message: String
}

public struct BlameLine: Codable, Hashable, Identifiable, Sendable {
    public var id: Int { lineNumber }
    public var lineNumber: Int
    public var sha: String
    public var shortSha: String
    public var author: String
    public var timestamp: Int64
    public var summary: String
    public var content: String
}

public struct UndoSnapshot: Codable, Hashable, Sendable {
    public var label: String
    public var preRef: String?
    public var preSha: String
    public var postRef: String?
    public var postSha: String
}

public struct UndoStateInfo: Codable, Hashable, Sendable {
    public var canUndo: Bool
    public var canRedo: Bool
    public var undoLabel: String?
    public var redoLabel: String?

    public static let empty = UndoStateInfo(canUndo: false, canRedo: false, undoLabel: nil, redoLabel: nil)
}

public enum AvatarKind: String, Codable, CaseIterable, Sendable {
    case creature, photo, initials
}

public enum ThemeName: String, Codable, CaseIterable, Sendable {
    case system
    case dark
    case light

    /// Saved values from earlier releases ("midnight", "high-contrast") and any
    /// unknown value fall back to the default dark theme instead of failing the
    /// whole config decode.
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = (try? container.decode(String.self)) ?? ""
        self = ThemeName(rawValue: raw) ?? .dark
    }

    public var displayName: String {
        switch self {
        case .system: return "System"
        case .dark: return "Dark"
        case .light: return "Light"
        }
    }
}

public struct ProfileConfig: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var avatarColor: String
    public var avatarType: AvatarKind
    public var avatarCreature: String
    public var avatarPhoto: String
    public var gitName: String
    public var gitEmail: String
    public var sshKeyPath: String
    public var gpgKeyId: String
    public var signCommits: Bool
    public var defaultTheme: ThemeName

    public init(
        id: String,
        name: String,
        avatarColor: String = "#1fb59b",
        avatarType: AvatarKind = .creature,
        avatarCreature: String = "octopus",
        avatarPhoto: String = "",
        gitName: String = "",
        gitEmail: String = "",
        sshKeyPath: String = "",
        gpgKeyId: String = "",
        signCommits: Bool = false,
        defaultTheme: ThemeName = .dark
    ) {
        self.id = id
        self.name = name
        self.avatarColor = avatarColor
        self.avatarType = avatarType
        self.avatarCreature = avatarCreature
        self.avatarPhoto = avatarPhoto
        self.gitName = gitName
        self.gitEmail = gitEmail
        self.sshKeyPath = sshKeyPath
        self.gpgKeyId = gpgKeyId
        self.signCommits = signCommits
        self.defaultTheme = defaultTheme
    }
}

public struct WorkspaceConfig: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var description: String
    public var repoPaths: [String]

    public init(id: String, name: String, description: String = "", repoPaths: [String] = []) {
        self.id = id
        self.name = name
        self.description = description
        self.repoPaths = repoPaths
    }
}

public struct WorkspaceRepoSummary: Codable, Hashable, Identifiable, Sendable {
    public var id: String { path }
    public var path: String
    public var name: String
    public var branch: String?
    public var dirtyCount: Int
    public var ahead: Int
    public var behind: Int
    public var stashCount: Int
    public var isValid: Bool
}

public struct DiscoveredRepo: Codable, Hashable, Identifiable, Sendable {
    public var id: String { path }
    public var path: String
    public var relativePath: String
    public var name: String
    public var branch: String?
    public var dirtyCount: Int
}

public enum ForgeProvider: String, Codable, CaseIterable, Sendable {
    case github, gitlab, gitea
}

public struct ForgeAccount: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var provider: ForgeProvider
    public var label: String
    public var host: String
    public var token: String
    public var username: String

    public init(id: String, provider: ForgeProvider, label: String, host: String, token: String, username: String = "") {
        self.id = id
        self.provider = provider
        self.label = label
        self.host = host
        self.token = token
        self.username = username
    }
}

public struct ForgeRemoteInfo: Codable, Hashable, Sendable {
    public var provider: ForgeProvider
    public var host: String
    public var owner: String
    public var repo: String
    public var remoteName: String
}

public struct ForgePullRequest: Codable, Hashable, Identifiable, Sendable {
    public var id: UInt64
    public var number: UInt64
    public var title: String
    public var state: String
    public var author: String
    public var sourceBranch: String
    public var targetBranch: String
    public var url: String
    public var isDraft: Bool
    public var updatedAt: String
    public var repoName: String
    public var repoPath: String
    public var provider: String
}

public struct ForgeIssue: Codable, Hashable, Identifiable, Sendable {
    public var id: UInt64
    public var number: UInt64
    public var title: String
    public var state: String
    public var author: String
    public var labels: [String]
    public var url: String
    public var updatedAt: String
    public var repoName: String
    public var repoPath: String
    public var provider: String
}

public struct LaunchpadData: Codable, Hashable, Sendable {
    public var pullRequests: [ForgePullRequest]
    public var issues: [ForgeIssue]
    public var wipRepos: [WorkspaceRepoSummary]
    public var errors: [String]
}

public enum AiProvider: String, Codable, CaseIterable, Sendable {
    case ollama, openai, anthropic, gemini, custom
}

public struct AiConfig: Codable, Hashable, Sendable {
    public var provider: AiProvider
    public var baseUrl: String
    public var apiKey: String
    public var model: String
    public var systemPrompt: String

    public static let `default` = AiConfig(
        provider: .ollama,
        baseUrl: "http://localhost:11434",
        apiKey: "",
        model: "llama3.2",
        systemPrompt: "Write a concise, clear Conventional Commits message (50-char title + optional bullet body) summarizing the staged git diff. Output JSON with fields `title` and `body`."
    )
}

public struct GeneratedCommitMessage: Codable, Hashable, Sendable {
    public var title: String
    public var body: String
}

public struct PatchBundle: Codable, Hashable, Sendable {
    public var content: String
    public var fileCount: Int
    public var summary: String
}

public struct GistShareResult: Codable, Hashable, Sendable {
    public var url: String
    public var rawUrl: String
    public var id: String
}

public struct AppConfig: Codable, Hashable, Sendable {
    public var theme: ThemeName
    public var recentRepos: [String]
    public var openTabs: [String]
    public var activeTab: String?
    public var activeProfileId: String?
    public var profiles: [ProfileConfig]
    public var workspaces: [WorkspaceConfig]
    public var forgeAccounts: [ForgeAccount]
    public var aiConfig: AiConfig
    public var fontSize: Int
    public var diffMode: String // "unified" | "split"
    public var autoFetchMinutes: Int

    public static let `default` = AppConfig(
        theme: .dark,
        recentRepos: [],
        openTabs: [],
        activeTab: nil,
        activeProfileId: "default",
        profiles: [
            ProfileConfig(
                id: "default",
                name: "Default Profile",
                avatarColor: "#1fb59b",
                avatarType: .creature,
                avatarCreature: "octopus"
            )
        ],
        workspaces: [],
        forgeAccounts: [],
        aiConfig: .default,
        fontSize: 13,
        diffMode: "unified",
        autoFetchMinutes: 0
    )
}

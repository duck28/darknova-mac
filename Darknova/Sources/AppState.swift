import Foundation
import Observation
import AppKit

public enum MainTabView: Hashable {
    case repo, newTab, launchpad, workspaces
}

public enum CenterOverlayMode: Hashable {
    case graph, diff, conflict, rebase, blame, history
}

public struct SelectedDiffTarget: Hashable {
    public var filePath: String
    public var mode: String // "unstaged" | "staged" | "commit" | "untracked" | "stash"
    public var sha: String?
}

public enum ActiveActionSheet: Identifiable {
    case branch(startPoint: String?)
    case tag(targetSha: String?)
    case stash
    case remote
    case worktree
    case submodule
    case gitflowInit
    case gitflowStart

    public var id: String {
        switch self {
        case .branch: return "branch"
        case .tag: return "tag"
        case .stash: return "stash"
        case .remote: return "remote"
        case .worktree: return "worktree"
        case .submodule: return "submodule"
        case .gitflowInit: return "gitflowInit"
        case .gitflowStart: return "gitflowStart"
        }
    }
}

public struct ToastNotice: Identifiable, Hashable {
    public let id = UUID()
    public let kind: String // "info" | "success" | "error"
    public let text: String
}

@MainActor
@Observable
public final class AppState {
    public let configStore = ConfigStore()
    public let undoStore = UndoManagerStore()

    public var config: AppConfig
    public var mainView: MainTabView = .newTab
    public var activeRepoPath: String?

    public var terminalOpen = false
    public var leftSidebarVisible = true
    public var rightInspectorVisible = true
    public var terminalHeight: CGFloat = 220
    public var settingsOpen = false
    public var settingsTab: String = "profiles"
    public var commandPaletteOpen = false
    public var openWorkspaceOpen = false
    public var patchSheetOpen = false
    public var patchInitialMode: String = "create"
    public var selectedWorkspaceId: String?
    public var actionSheet: ActiveActionSheet?
    public var toasts: [ToastNotice] = []

    // Active repo state
    public var loading = false
    public var commits: [CommitInfo] = []
    public var status: RepoStatus?
    public var branches: [BranchInfo] = []
    public var remotes: [RemoteInfo] = []
    public var tags: [TagInfo] = []
    public var stashes: [StashEntry] = []
    public var worktrees: [WorktreeInfo] = []
    public var submodules: [SubmoduleInfo] = []
    public var lfsStatus: LfsStatus?
    public var gitflow: GitFlowConfig?
    public var undoState: UndoStateInfo = .empty
    public var pullRequests: [ForgePullRequest] = []
    public var issues: [ForgeIssue] = []

    public var searchQuery = ""
    public var branchFilter = ""

    public var selectedView: String = "wip" // "wip" | "commit"
    public var selectedCommit: CommitInfo?
    public var selectedCommitFiles: [CommitFileChange] = []
    public var centerMode: CenterOverlayMode = .graph
    public var diffTarget: SelectedDiffTarget?
    public var currentDiff: FileDiff?
    public var conflictData: ConflictFileData?
    public var rebaseOntoSha: String?
    public var rebaseCommits: [RebaseCommitItem] = []
    public var blameLines: [BlameLine] = []
    public var fileHistoryCommits: [CommitInfo] = []

    /// macOS appearance, used when the theme is set to System.
    public var systemIsDark: Bool = AppState.readSystemIsDark()
    @ObservationIgnored private var appearanceObserver: NSObjectProtocol?

    public var theme: AppTheme { AppTheme.resolve(config.theme, systemIsDark: systemIsDark) }
    public var activeProfile: ProfileConfig? {
        config.profiles.first(where: { $0.id == config.activeProfileId }) ?? config.profiles.first
    }

    public init() {
        let loaded = configStore.load()
        self.config = loaded
        self.selectedWorkspaceId = loaded.workspaces.first?.id
        appearanceObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("AppleInterfaceThemeChangedNotification"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let appState = self else { return }
            let dark = AppState.readSystemIsDark()
            Task { @MainActor in
                appState.systemIsDark = dark
            }
        }
        Task { await bootstrap() }
    }

    nonisolated static func readSystemIsDark() -> Bool {
        UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark"
    }

    public func bootstrap() async {
        var valid: [String] = []
        for tab in config.openTabs {
            if let root = try? await GitRunner.findRepoRoot(path: tab), !valid.contains(root) {
                valid.append(root)
            }
        }
        let active = config.activeTab.flatMap { valid.contains($0) ? $0 : nil } ?? valid.first
        config.openTabs = valid
        config.activeTab = active
        try? configStore.save(config)
        if let active {
            activeRepoPath = active
            mainView = .repo
            await loadRepo(active)
        }
    }

    public func saveConfig(_ next: AppConfig) {
        config = next
        try? configStore.save(next)
    }

    public func setTheme(_ theme: ThemeName) {
        var next = config
        next.theme = theme
        saveConfig(next)
    }

    public func toast(_ kind: String, _ text: String) {
        let item = ToastNotice(kind: kind, text: text)
        toasts.append(item)
        if toasts.count > 4 { toasts.removeFirst() }
        Task {
            try? await Task.sleep(for: .seconds(4))
            toasts.removeAll { $0.id == item.id }
        }
    }

    public func openRepoTab(_ path: String) async {
        do {
            let root = try await GitRunner.findRepoRoot(path: path)
            var next = config
            if !next.openTabs.contains(root) { next.openTabs.append(root) }
            next.recentRepos.removeAll { $0 == root }
            next.recentRepos.insert(root, at: 0)
            if next.recentRepos.count > 20 { next.recentRepos = Array(next.recentRepos.prefix(20)) }
            next.activeTab = root
            saveConfig(next)
            activeRepoPath = root
            mainView = .repo
            await loadRepo(root)
        } catch {
            toast("error", error.localizedDescription)
        }
    }

    public func closeRepoTab(_ path: String) {
        var next = config
        next.openTabs.removeAll { $0 == path }
        if activeRepoPath == path {
            activeRepoPath = next.openTabs.first
        }
        next.activeTab = activeRepoPath
        saveConfig(next)
        if let active = activeRepoPath {
            mainView = .repo
            Task { await loadRepo(active) }
        } else {
            mainView = .newTab
        }
    }

    public func selectRepoTab(_ path: String) {
        var next = config
        next.activeTab = path
        saveConfig(next)
        activeRepoPath = path
        mainView = .repo
        Task { await loadRepo(path) }
    }

    public func loadRepo(_ repoPath: String) async {
        loading = true
        centerMode = .graph
        selectedView = "wip"
        selectedCommit = nil
        selectedCommitFiles = []
        diffTarget = nil
        currentDiff = nil
        conflictData = nil
        searchQuery = ""
        branchFilter = ""
        await refreshCore()
        loading = false
        await refreshForge()
    }

    public func refreshCore() async {
        guard let repoPath = activeRepoPath else { return }
        async let c = GitService.getCommitGraph(repoPath: repoPath, limit: 350, skip: 0, search: searchQuery.isEmpty ? nil : searchQuery, branchFilter: branchFilter.isEmpty ? nil : branchFilter)
        async let st = GitService.getRepoStatus(repoPath: repoPath)
        async let br = GitService.listBranches(repoPath: repoPath)
        async let rm = GitService.listRemotes(repoPath: repoPath)
        async let tg = GitService.listTags(repoPath: repoPath)
        async let ss = GitService.listStashes(repoPath: repoPath)
        async let wt = GitService.listWorktrees(repoPath: repoPath)
        async let sm = GitService.listSubmodules(repoPath: repoPath)
        async let lfs = GitService.getLfsStatus(repoPath: repoPath)
        async let gf = GitService.getGitFlowConfig(repoPath: repoPath)
        async let undo = undoStore.info(repoPath: repoPath)

        commits = (try? await c) ?? []
        status = try? await st
        branches = (try? await br) ?? []
        remotes = (try? await rm) ?? []
        tags = (try? await tg) ?? []
        stashes = (try? await ss) ?? []
        worktrees = (try? await wt) ?? []
        submodules = await sm
        lfsStatus = await lfs
        gitflow = await gf
        undoState = await undo

        if centerMode == .diff, let target = diffTarget {
            currentDiff = try? await GitService.getFileDiff(repoPath: repoPath, filePath: target.filePath, mode: target.mode, sha: target.sha)
        }
        if let sel = selectedCommit {
            selectedCommit = commits.first(where: { $0.sha == sel.sha }) ?? sel
        }
    }

    public func refreshForge() async {
        guard let repoPath = activeRepoPath else { return }
        pullRequests = (try? await ForgeService.listPullRequests(repoPath: repoPath, accounts: config.forgeAccounts)) ?? []
        issues = (try? await ForgeService.listIssues(repoPath: repoPath, accounts: config.forgeAccounts)) ?? []
    }

    public func selectWip() {
        selectedView = "wip"
        selectedCommit = nil
        selectedCommitFiles = []
    }

    public func selectCommit(_ commit: CommitInfo) async {
        selectedView = "commit"
        selectedCommit = commit
        guard let repoPath = activeRepoPath else { return }
        selectedCommitFiles = (try? await GitService.getCommitFiles(repoPath: repoPath, sha: commit.sha)) ?? []
    }

    public func openDiff(_ target: SelectedDiffTarget) async {
        guard let repoPath = activeRepoPath else { return }
        do {
            currentDiff = try await GitService.getFileDiff(repoPath: repoPath, filePath: target.filePath, mode: target.mode, sha: target.sha)
            diffTarget = target
            centerMode = .diff
        } catch {
            toast("error", error.localizedDescription)
        }
    }

    public func openConflictEditor(_ filePath: String) async {
        guard let repoPath = activeRepoPath else { return }
        do {
            conflictData = try await GitService.getConflictFile(repoPath: repoPath, filePath: filePath)
            centerMode = .conflict
        } catch {
            toast("error", error.localizedDescription)
        }
    }

    public func openInteractiveRebase(_ ontoSha: String) async {
        guard let repoPath = activeRepoPath else { return }
        do {
            rebaseCommits = try await GitService.getInteractiveRebaseCommits(repoPath: repoPath, ontoSha: ontoSha)
            rebaseOntoSha = ontoSha
            centerMode = .rebase
        } catch {
            toast("error", error.localizedDescription)
        }
    }

    public func openBlame(_ filePath: String, rev: String? = nil) async {
        guard let repoPath = activeRepoPath else { return }
        do {
            blameLines = try await GitService.getFileBlame(repoPath: repoPath, filePath: filePath, rev: rev)
            diffTarget = SelectedDiffTarget(filePath: filePath, mode: "commit", sha: rev)
            centerMode = .blame
        } catch {
            toast("error", error.localizedDescription)
        }
    }

    public func openFileHistory(_ filePath: String) async {
        guard let repoPath = activeRepoPath else { return }
        do {
            fileHistoryCommits = try await GitService.getFileHistory(repoPath: repoPath, filePath: filePath)
            diffTarget = SelectedDiffTarget(filePath: filePath, mode: "commit", sha: nil)
            centerMode = .history
        } catch {
            toast("error", error.localizedDescription)
        }
    }

    public func closeCenterOverlay() {
        centerMode = .graph
        diffTarget = nil
        currentDiff = nil
        conflictData = nil
        rebaseOntoSha = nil
        rebaseCommits = []
    }

    public func runRecordedMutatingAction(label: String, _ work: () async throws -> String) async {
        guard let repoPath = activeRepoPath else { return }
        let pre = await GitService.captureHead(repoPath: repoPath)
        do {
            let msg = try await work()
            if let pre, let post = await GitService.captureHead(repoPath: repoPath) {
                await undoStore.record(
                    repoPath: repoPath,
                    snapshot: UndoSnapshot(label: label, preRef: pre.0, preSha: pre.1, postRef: post.0, postSha: post.1)
                )
            }
            await refreshCore()
            let firstLine = msg.split(separator: "\n").first.map(String.init) ?? label
            toast("success", firstLine.isEmpty ? label : firstLine)
        } catch {
            toast("error", "\(label) failed: \(error.localizedDescription)")
        }
    }

    public static func pickDirectory(title: String = "Select Folder") -> String? {
        let panel = NSOpenPanel()
        panel.title = title
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        return panel.runModal() == .OK ? panel.url?.path : nil
    }

    public static func pickFile(title: String = "Select File", allowedExtensions: [String] = []) -> URL? {
        let panel = NSOpenPanel()
        panel.title = title
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        if !allowedExtensions.isEmpty {
            panel.allowedContentTypes = allowedExtensions.compactMap { .init(filenameExtension: $0) }
        }
        return panel.runModal() == .OK ? panel.url : nil
    }
}

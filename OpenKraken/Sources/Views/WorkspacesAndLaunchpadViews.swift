import SwiftUI
import AppKit

public struct NewTabView: View {
    @Environment(AppState.self) private var state
    @State private var mode = "menu"
    @State private var cloneUrl = ""
    @State private var destDir = ""
    @State private var initBranch = "main"
    @State private var busy = false

    public init() {}

    public var body: some View {
        let t = state.theme
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack {
                    HStack(spacing: 12) {
                        OpenKrakenLogoView(size: 48)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("OpenKraken").font(.system(size: 20, weight: .bold))
                            Text("Free & Open-Source Git GUI — All Pro features unlocked locally with zero paywalls.")
                                .font(.system(size: 12)).foregroundStyle(t.textSecondary)
                        }
                    }
                    Spacer()
                    Button {
                        state.mainView = .launchpad
                    } label: {
                        Label("Open Launchpad", systemImage: "paperplane.fill").font(.system(size: 12, weight: .medium))
                    }
                    .buttonStyle(.bordered)
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 185, maximum: 260), spacing: 12)], spacing: 12) {
                    actionCard(title: "Open a Repo", subtitle: "Browse for an existing local Git repository folder.", icon: "folder.badge.plus", color: t.accentTeal) {
                        if let dir = AppState.pickDirectory(title: "Open Local Git Repository") {
                            Task { await state.openRepoTab(dir) }
                        }
                    }
                    actionCard(title: "Open Workspace", subtitle: "Recursively discover all Git repositories inside a directory tree.", icon: "folder.badge.gearshape", color: t.accentBlue) {
                        state.openWorkspaceOpen = true
                    }
                    actionCard(title: "Clone a Repo", subtitle: "Clone from GitHub, GitLab, Gitea, or any SSH/HTTPS URL.", icon: "arrow.down.circle", color: t.accentPurple) {
                        mode = (mode == "clone") ? "menu" : "clone"
                    }
                    actionCard(title: "Init New Repo", subtitle: "Create a brand new local Git repository in any folder.", icon: "plus.rectangle.on.folder", color: t.accentGreen) {
                        mode = (mode == "init") ? "menu" : "init"
                    }
                }

                if mode == "clone" {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("CLONE REPOSITORY").font(.system(size: 11, weight: .semibold)).foregroundStyle(t.accentPurple)
                        HStack {
                            TextField("https://github.com/user/repo.git", text: $cloneUrl).textFieldStyle(.roundedBorder)
                            TextField("Destination path", text: $destDir).textFieldStyle(.roundedBorder)
                            Button("Browse") {
                                if let dir = AppState.pickDirectory(title: "Select Parent Folder") {
                                    let repoName = URL(string: cloneUrl)?.deletingPathExtension().lastPathComponent ?? "repo"
                                    destDir = "\(dir)/\(repoName)"
                                }
                            }
                        }
                        HStack {
                            Spacer()
                            Button(busy ? "Cloning..." : "Clone Repository") {
                                Task {
                                    busy = true
                                    do {
                                        let root = try await GitRunner.cloneRepo(url: cloneUrl, destination: destDir, profile: state.activeProfile)
                                        await state.openRepoTab(root)
                                    } catch { state.toast("error", error.localizedDescription) }
                                    busy = false
                                }
                            }
                            .buttonStyle(.borderedProminent).tint(t.accentTeal).disabled(busy || cloneUrl.isEmpty || destDir.isEmpty)
                        }
                    }
                    .padding(14).background(t.bgSidebar).overlay(RoundedRectangle(cornerRadius: 8).stroke(t.borderDefault, lineWidth: 1)).clipShape(RoundedRectangle(cornerRadius: 8))
                }

                if mode == "init" {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("INITIALIZE REPOSITORY").font(.system(size: 11, weight: .semibold)).foregroundStyle(t.accentGreen)
                        HStack {
                            TextField("Target folder path", text: $destDir).textFieldStyle(.roundedBorder)
                            Button("Browse") {
                                if let dir = AppState.pickDirectory(title: "Select Folder to Initialize") { destDir = dir }
                            }
                            TextField("Initial branch", text: $initBranch).textFieldStyle(.roundedBorder).frame(width: 140)
                        }
                        HStack {
                            Spacer()
                            Button(busy ? "Initializing..." : "Initialize Repo") {
                                Task {
                                    busy = true
                                    do {
                                        let root = try await GitRunner.initRepo(path: destDir, initialBranch: initBranch)
                                        await state.openRepoTab(root)
                                    } catch { state.toast("error", error.localizedDescription) }
                                    busy = false
                                }
                            }
                            .buttonStyle(.borderedProminent).tint(t.accentGreen).disabled(busy || destDir.isEmpty)
                        }
                    }
                    .padding(14).background(t.bgSidebar).overlay(RoundedRectangle(cornerRadius: 8).stroke(t.borderDefault, lineWidth: 1)).clipShape(RoundedRectangle(cornerRadius: 8))
                }

                VStack(alignment: .leading, spacing: 10) {
                    Label("RECENT REPOSITORIES", systemImage: "sparkles")
                        .font(.system(size: 11, weight: .semibold)).foregroundStyle(t.textSecondary)
                    if state.config.recentRepos.isEmpty {
                        Text("No recent repositories yet. Click \"Open a Repo\" or \"Open Workspace\" above.")
                            .font(.system(size: 12)).foregroundStyle(t.textMuted)
                            .frame(maxWidth: .infinity).padding(22)
                            .background(t.bgSidebar).clipShape(RoundedRectangle(cornerRadius: 8))
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 10)], spacing: 10) {
                            ForEach(state.config.recentRepos, id: \.self) { repo in
                                HStack(spacing: 10) {
                                    Image(systemName: "folder.fill").foregroundStyle(t.accentTeal)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(URL(fileURLWithPath: repo).lastPathComponent).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                                        Text(repo).font(.system(size: 10, design: .monospaced)).foregroundStyle(t.textMuted).lineLimit(1).truncationMode(.middle)
                                    }
                                    Spacer()
                                }
                                .padding(10)
                                .background(t.bgSidebar)
                                .overlay(RoundedRectangle(cornerRadius: 6).stroke(t.borderSubtle, lineWidth: 1))
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                                .onTapGesture { Task { await state.openRepoTab(repo) } }
                            }
                        }
                    }
                }
            }
            .padding(30)
            .frame(maxWidth: 960)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(t.bgCanvas)
    }

    @ViewBuilder
    private func actionCard(title: String, subtitle: String, icon: String, color: Color, action: @escaping () -> Void) -> some View {
        let t = state.theme
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: icon).font(.system(size: 18)).foregroundStyle(color)
                Text(title).font(.system(size: 13.5, weight: .semibold)).foregroundStyle(t.textPrimary)
                Text(subtitle).font(.system(size: 11.5)).foregroundStyle(t.textSecondary).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
            .background(t.bgElevated)
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(t.borderDefault, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }
}

public struct WorkspacesView: View {
    @Environment(AppState.self) private var state
    @State private var summaries: [WorkspaceRepoSummary] = []
    @State private var loading = false
    @State private var newName = ""
    @State private var creating = false

    public init() {}

    public var body: some View {
        let t = state.theme
        let selectedWs = state.config.workspaces.first(where: { $0.id == state.selectedWorkspaceId }) ?? state.config.workspaces.first

        HSplitView {
            VStack(alignment: .leading, spacing: 8) {
                // Full labels when they fit; icon-only buttons (with tooltips) in a narrow column.
                ViewThatFits(in: .horizontal) {
                    workspacesHeader(iconOnly: false)
                    workspacesHeader(iconOnly: true)
                }

                if creating {
                    HStack {
                        TextField("Workspace name", text: $newName).textFieldStyle(.roundedBorder)
                        Button("Add") {
                            guard !newName.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                            let ws = WorkspaceConfig(id: "ws-\(Date().timeIntervalSince1970)", name: newName.trimmingCharacters(in: .whitespaces))
                            var next = state.config
                            next.workspaces.append(ws)
                            state.saveConfig(next)
                            state.selectedWorkspaceId = ws.id
                            newName = ""; creating = false
                        }
                        .controlSize(.small)
                        .fixedSize()
                    }
                }

                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(state.config.workspaces) { ws in
                            let isSel = ws.id == selectedWs?.id
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(ws.name).font(.system(size: 12, weight: .semibold)).lineLimit(1).truncationMode(.tail)
                                    Text("\(ws.repoPaths.count) repo(s)").font(.system(size: 10)).foregroundStyle(t.textMuted).lineLimit(1)
                                }
                                Spacer(minLength: 4)
                                Button {
                                    var next = state.config
                                    next.workspaces.removeAll { $0.id == ws.id }
                                    state.saveConfig(next)
                                    if state.selectedWorkspaceId == ws.id { state.selectedWorkspaceId = next.workspaces.first?.id }
                                } label: { Image(systemName: "trash").font(.system(size: 11)).foregroundStyle(t.accentRed) }
                                .buttonStyle(.plain)
                                .fixedSize()
                                .help("Delete workspace")
                            }
                            .padding(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(isSel ? t.accentTeal.opacity(0.16) : .clear)
                            .foregroundStyle(isSel ? t.accentTeal : t.textPrimary)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .onTapGesture { state.selectedWorkspaceId = ws.id }
                        }
                    }
                }
            }
            .padding(12)
            .frame(minWidth: 220, idealWidth: 260, maxWidth: 320)
            .background(t.bgSidebar)

            VStack(alignment: .leading, spacing: 14) {
                if let ws = selectedWs {
                    ViewThatFits(in: .horizontal) {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(ws.name).font(.system(size: 17, weight: .bold)).lineLimit(1)
                                Text("\(ws.repoPaths.count) repositories in workspace").font(.system(size: 12)).foregroundStyle(t.textSecondary)
                            }
                            Spacer()
                            workspaceActionButtons(ws)
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            Text(ws.name).font(.system(size: 17, weight: .bold)).lineLimit(1)
                            workspaceActionButtons(ws)
                        }
                    }

                    List(summaries) { s in
                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(s.name).font(.system(size: 12.5, weight: .semibold)).lineLimit(1)
                                Text(s.path).font(.system(size: 10.5, design: .monospaced)).foregroundStyle(t.textMuted).lineLimit(1).truncationMode(.middle)
                            }
                            Spacer(minLength: 4)
                            Text(s.branch ?? "detached").font(.system(size: 11)).lineLimit(1).truncationMode(.tail).padding(.horizontal, 6).padding(.vertical, 2).background(t.bgElevated).clipShape(RoundedRectangle(cornerRadius: 4))
                            Text(s.dirtyCount > 0 ? "\(s.dirtyCount) dirty" : "Clean")
                                .font(.system(size: 11)).foregroundStyle(s.dirtyCount > 0 ? t.accentAmber : t.accentGreen)
                                .lineLimit(1)
                                .frame(width: 68, alignment: .trailing)
                            Text("↑\(s.ahead) ↓\(s.behind)").font(.system(size: 11, design: .monospaced)).lineLimit(1).frame(width: 56)
                            Button("Open Tab") { Task { await state.openRepoTab(s.path) } }.controlSize(.small).fixedSize()
                        }
                    }
                    .scrollContentBackground(.hidden)
                } else {
                    Text("Select or create a Workspace, or click Scan to discover Git repos in a folder.")
                        .foregroundStyle(t.textMuted)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .padding(20)
            .frame(minWidth: 360, maxWidth: .infinity)
            .background(t.bgCanvas)
            .task(id: "\(selectedWs?.id ?? "")-\(selectedWs?.repoPaths.count ?? 0)") {
                await reloadSummaries(selectedWs)
            }
        }
    }

    @ViewBuilder
    private func workspacesHeader(iconOnly: Bool) -> some View {
        let t = state.theme
        HStack(spacing: 6) {
            Label("WORKSPACES", systemImage: "square.stack.3d.up.fill")
                .font(.system(size: 11, weight: .semibold)).foregroundStyle(t.textSecondary)
                .lineLimit(1)
                .truncationMode(.tail)
                .layoutPriority(-1)
            Spacer(minLength: 4)
            if iconOnly {
                Button { state.openWorkspaceOpen = true } label: { Image(systemName: "magnifyingglass") }
                    .controlSize(.small)
                    .fixedSize()
                    .help("Scan a folder for Git repositories")
                Button { creating.toggle() } label: { Image(systemName: "plus") }
                    .buttonStyle(.borderedProminent).tint(t.accentTeal).controlSize(.small)
                    .fixedSize()
                    .help("New workspace")
            } else {
                Button("Scan") { state.openWorkspaceOpen = true }
                    .controlSize(.small)
                    .fixedSize()
                    .help("Scan a folder for Git repositories")
                Button("New") { creating.toggle() }
                    .buttonStyle(.borderedProminent).tint(t.accentTeal).controlSize(.small)
                    .fixedSize()
                    .help("New workspace")
            }
        }
    }

    @ViewBuilder
    private func workspaceActionButtons(_ ws: WorkspaceConfig) -> some View {
        HStack(spacing: 8) {
            Button("Add Repo") {
                if let dir = AppState.pickDirectory(title: "Add Repository to Workspace") {
                    Task {
                        if let root = try? await GitRunner.findRepoRoot(path: dir) {
                            var next = state.config
                            if let idx = next.workspaces.firstIndex(where: { $0.id == ws.id }), !next.workspaces[idx].repoPaths.contains(root) {
                                next.workspaces[idx].repoPaths.append(root)
                                state.saveConfig(next)
                            }
                        }
                    }
                }
            }
            Button("Fetch All") {
                Task {
                    loading = true
                    for p in ws.repoPaths { _ = try? await GitService.fetchAll(repoPath: p, profile: state.activeProfile) }
                    await reloadSummaries(ws)
                    state.toast("success", "Fetched workspace repositories")
                }
            }
            Button("Pull All") {
                Task {
                    loading = true
                    for p in ws.repoPaths { _ = try? await GitService.pullRepo(repoPath: p, profile: state.activeProfile) }
                    await reloadSummaries(ws)
                    state.toast("success", "Pulled workspace repositories")
                }
            }
        }
    }

    private func reloadSummaries(_ ws: WorkspaceConfig?) async {
        guard let ws else { summaries = []; return }
        loading = true
        var out: [WorkspaceRepoSummary] = []
        for p in ws.repoPaths { out.append(await GitService.summarizeRepoForWorkspace(repoPath: p)) }
        summaries = out
        loading = false
    }
}

public struct OpenWorkspaceSheet: View {
    @Environment(AppState.self) private var state
    @State private var rootPath = ""
    @State private var workspaceName = ""
    @State private var maxDepth = 5
    @State private var scanning = false
    @State private var repos: [DiscoveredRepo] = []
    @State private var selected: Set<String> = []
    @State private var filterText = ""

    public init() {}

    public var body: some View {
        let t = state.theme
        let filtered = repos.filter {
            filterText.isEmpty || $0.name.localizedCaseInsensitiveContains(filterText) || $0.relativePath.localizedCaseInsensitiveContains(filterText)
        }

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Open Workspace — Recursive Git Discovery", systemImage: "folder.badge.gearshape")
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
                Button("Close") { state.openWorkspaceOpen = false }
            }

            HStack {
                TextField("Root directory to scan...", text: $rootPath).textFieldStyle(.roundedBorder)
                Button("Browse...") {
                    if let dir = AppState.pickDirectory(title: "Select Root Folder to Scan") {
                        rootPath = dir
                        workspaceName = URL(fileURLWithPath: dir).lastPathComponent
                        Task { await runScan() }
                    }
                }
                .buttonStyle(.borderedProminent).tint(t.accentTeal)
                Picker("Depth", selection: $maxDepth) {
                    ForEach([2, 3, 4, 5, 6, 8], id: \.self) { d in Text("Depth \(d)").tag(d) }
                }
                .frame(width: 100)
                Button("Scan") { Task { await runScan() } }.disabled(scanning || rootPath.isEmpty)
            }

            HStack {
                TextField("Workspace Name", text: $workspaceName).textFieldStyle(.roundedBorder).frame(width: 200)
                Spacer()
                TextField("Filter repos...", text: $filterText).textFieldStyle(.roundedBorder).frame(width: 180)
                Button("All") { selected = Set(repos.map(\.path)) }
                Button("Clear") { selected = [] }
            }

            List(filtered) { repo in
                let isSel = selected.contains(repo.path)
                HStack {
                    Image(systemName: isSel ? "checkmark.square.fill" : "square").foregroundStyle(isSel ? t.accentTeal : t.textMuted)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(repo.name).font(.system(size: 12.5, weight: .semibold)).lineLimit(1)
                        Text(repo.relativePath).font(.system(size: 10.5, design: .monospaced)).foregroundStyle(t.textMuted).lineLimit(1).truncationMode(.middle)
                    }
                    Spacer()
                    if repo.dirtyCount > 0 {
                        Text("\(repo.dirtyCount) dirty").font(.system(size: 10.5)).foregroundStyle(t.accentAmber)
                    }
                    Text(repo.branch ?? "HEAD").font(.system(size: 11)).padding(.horizontal, 6).padding(.vertical, 2).background(t.bgElevated).clipShape(RoundedRectangle(cornerRadius: 4))
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    if isSel { selected.remove(repo.path) } else { selected.insert(repo.path) }
                }
            }

            HStack {
                Text("\(selected.count) of \(repos.count) selected").font(.system(size: 12)).foregroundStyle(t.textSecondary)
                Spacer()
                Button("Cancel") { state.openWorkspaceOpen = false }
                Button("Open Workspace (\(selected.count))") {
                    let paths = repos.filter { selected.contains($0.path) }.map(\.path)
                    guard !paths.isEmpty else { return }
                    let name = workspaceName.trimmingCharacters(in: .whitespaces).isEmpty ? "Workspace" : workspaceName
                    let ws = WorkspaceConfig(id: "ws-\(Date().timeIntervalSince1970)", name: name, description: "Discovered from \(rootPath)", repoPaths: paths)
                    var next = state.config
                    next.workspaces.append(ws)
                    state.saveConfig(next)
                    state.selectedWorkspaceId = ws.id
                    state.mainView = .workspaces
                    state.openWorkspaceOpen = false
                    state.toast("success", "Opened workspace \"\(name)\" with \(paths.count) repo(s)")
                }
                .buttonStyle(.borderedProminent).tint(t.accentTeal).disabled(selected.isEmpty || scanning)
            }
        }
        .padding(18)
        .frame(minWidth: 520, idealWidth: 680, maxWidth: 860, minHeight: 420, idealHeight: 540, maxHeight: 720)
    }

    private func runScan() async {
        scanning = true
        do {
            let found = try await GitRunner.discoverGitRepos(rootPath: rootPath, maxDepth: maxDepth)
            repos = found
            selected = Set(found.map(\.path))
        } catch {
            state.toast("error", error.localizedDescription)
        }
        scanning = false
    }
}

public struct LaunchpadView: View {
    @Environment(AppState.self) private var state
    @State private var data: LaunchpadData?
    @State private var loading = false
    @State private var filterText = ""

    public init() {}

    public var body: some View {
        let t = state.theme
        let paths = Array(Set(state.config.openTabs + state.config.recentRepos.prefix(8) + state.config.workspaces.flatMap(\.repoPaths)))
        let q = filterText.trimmingCharacters(in: .whitespacesAndNewlines)

        GeometryReader { geo in
            let sideBySide = geo.size.width >= 760

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 10) {
                            Label("Launchpad", systemImage: "paperplane.fill").font(.system(size: 18, weight: .bold))
                            Spacer()
                            TextField("Filter PRs, issues, repos...", text: $filterText)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 220)
                            Button(loading ? "Refreshing..." : "Refresh") {
                                Task { await load(paths: paths) }
                            }
                            .disabled(loading)
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Label("Launchpad", systemImage: "paperplane.fill").font(.system(size: 18, weight: .bold))
                                Spacer()
                                Button(loading ? "Refreshing..." : "Refresh") {
                                    Task { await load(paths: paths) }
                                }
                                .disabled(loading)
                            }
                            TextField("Filter PRs, issues, repos...", text: $filterText)
                                .textFieldStyle(.roundedBorder)
                        }
                    }

                    if let d = data {
                        let wip = d.wipRepos.filter { q.isEmpty || $0.name.localizedCaseInsensitiveContains(q) }
                        let prs = d.pullRequests.filter { q.isEmpty || $0.title.localizedCaseInsensitiveContains(q) || $0.repoName.localizedCaseInsensitiveContains(q) }
                        let issues = d.issues.filter { q.isEmpty || $0.title.localizedCaseInsensitiveContains(q) || $0.repoName.localizedCaseInsensitiveContains(q) }

                        GroupBox("Work In Progress (\(wip.count))") {
                            if wip.isEmpty {
                                Text("All tracked repositories are clean.").font(.system(size: 12)).foregroundStyle(t.textMuted).padding(6)
                            } else {
                                ForEach(wip) { w in
                                    HStack {
                                        Text(w.name).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                                        Text(w.branch ?? "detached").font(.system(size: 11)).foregroundStyle(t.textSecondary).lineLimit(1)
                                        Spacer(minLength: 4)
                                        if w.dirtyCount > 0 { Text("\(w.dirtyCount) dirty").foregroundStyle(t.accentAmber).lineLimit(1).fixedSize() }
                                        Button("Open") { Task { await state.openRepoTab(w.path) } }.controlSize(.small).fixedSize()
                                    }
                                    .padding(.vertical, 3)
                                }
                            }
                        }

                        if sideBySide {
                            HStack(alignment: .top, spacing: 14) {
                                prBox(prs: prs, theme: t)
                                issuesBox(issues: issues, theme: t)
                            }
                        } else {
                            VStack(alignment: .leading, spacing: 14) {
                                prBox(prs: prs, theme: t)
                                issuesBox(issues: issues, theme: t)
                            }
                        }
                    }
                }
                .padding(24)
            }
        }
        .background(t.bgCanvas)
        .task { await load(paths: paths) }
    }

    @ViewBuilder
    private func prBox(prs: [ForgePullRequest], theme t: KrakenTheme) -> some View {
        GroupBox("Open Pull Requests (\(prs.count))") {
            if prs.isEmpty {
                Text("No open pull requests.").font(.system(size: 12)).foregroundStyle(t.textMuted).frame(maxWidth: .infinity, alignment: .leading).padding(6)
            } else {
                ForEach(prs) { pr in
                    HStack {
                        VStack(alignment: .leading) {
                            Text("#\(pr.number) \(pr.title)").font(.system(size: 12, weight: .semibold)).lineLimit(1)
                            Text("\(pr.repoName) · \(pr.sourceBranch) → \(pr.targetBranch)").font(.system(size: 11)).foregroundStyle(t.textMuted).lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        Button("Checkout") {
                            Task {
                                _ = try? await ForgeService.checkoutPullRequest(repoPath: pr.repoPath, prNumber: pr.number, sourceBranch: pr.sourceBranch)
                                await state.openRepoTab(pr.repoPath)
                            }
                        }.controlSize(.small).fixedSize()
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }

    @ViewBuilder
    private func issuesBox(issues: [ForgeIssue], theme t: KrakenTheme) -> some View {
        GroupBox("Open Issues (\(issues.count))") {
            if issues.isEmpty {
                Text("No open issues.").font(.system(size: 12)).foregroundStyle(t.textMuted).frame(maxWidth: .infinity, alignment: .leading).padding(6)
            } else {
                ForEach(issues) { iss in
                    HStack {
                        VStack(alignment: .leading) {
                            Text("#\(iss.number) \(iss.title)").font(.system(size: 12, weight: .semibold)).lineLimit(1)
                            Text("\(iss.repoName) · \(iss.author)").font(.system(size: 11)).foregroundStyle(t.textMuted).lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        if let url = URL(string: iss.url) {
                            Button("Open") { NSWorkspace.shared.open(url) }.controlSize(.small).fixedSize()
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }

    private func load(paths: [String]) async {
        loading = true
        data = await ForgeService.getLaunchpadSummary(repoPaths: paths, accounts: state.config.forgeAccounts)
        loading = false
    }
}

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
            VStack(alignment: .leading, spacing: 28) {
                HStack(alignment: .bottom) {
                    HStack(alignment: .center, spacing: 16) {
                        AppLogoView(size: 44)
                        VStack(alignment: .leading, spacing: 6) {
                            Text("DARKNOVA")
                                .font(.system(size: 44, weight: .bold))
                                .tracking(-0.9)
                                .lineSpacing(0)
                                .foregroundStyle(t.fg)
                            Text("A free, open-source Git client. Every feature included.")
                                .font(AppFont.body(13))
                                .foregroundStyle(t.soft)
                        }
                    }
                    Spacer()
                    Button {
                        state.mainView = .launchpad
                    } label: {
                        Label("Open Launchpad", systemImage: "paperplane")
                    }
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 185, maximum: 260), spacing: 16)], spacing: 16) {
                    actionCard(number: "01", title: "Open a Repo", subtitle: "Browse for an existing local Git repository folder.", icon: "folder") {
                        if let dir = AppState.pickDirectory(title: "Open Local Git Repository") {
                            Task { await state.openRepoTab(dir) }
                        }
                    }
                    actionCard(number: "02", title: "Open Workspace", subtitle: "Recursively discover all Git repositories inside a directory tree.", icon: "folder.badge.gearshape") {
                        state.openWorkspaceOpen = true
                    }
                    actionCard(number: "03", title: "Clone a Repo", subtitle: "Clone from GitHub, GitLab, Gitea, or any SSH/HTTPS URL.", icon: "arrow.down.to.line", active: mode == "clone") {
                        mode = (mode == "clone") ? "menu" : "clone"
                    }
                    actionCard(number: "04", title: "Init New Repo", subtitle: "Create a brand new local Git repository in any folder.", icon: "plus.rectangle.on.folder", active: mode == "init") {
                        mode = (mode == "init") ? "menu" : "init"
                    }
                }

                if mode == "clone" {
                    VStack(alignment: .leading, spacing: 10) {
                        AppSectionHeader("Clone repository")
                        HStack(spacing: 8) {
                            TextField("https://github.com/user/repo.git", text: $cloneUrl).appField()
                            TextField("Destination path", text: $destDir).appField()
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
                            .buttonStyle(AppButtonStyle(.primary))
                            .disabled(busy || cloneUrl.isEmpty || destDir.isEmpty)
                        }
                    }
                }

                if mode == "init" {
                    VStack(alignment: .leading, spacing: 10) {
                        AppSectionHeader("Initialize repository")
                        HStack(spacing: 8) {
                            TextField("Target folder path", text: $destDir).appField()
                            Button("Browse") {
                                if let dir = AppState.pickDirectory(title: "Select Folder to Initialize") { destDir = dir }
                            }
                            TextField("Initial branch", text: $initBranch).appField().frame(width: 140)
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
                            .buttonStyle(AppButtonStyle(.primary))
                            .disabled(busy || destDir.isEmpty)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 0) {
                    AppSectionHeader("Recent repositories") {
                        Text("\(state.config.recentRepos.count)")
                            .font(AppFont.mono(10.5))
                            .foregroundStyle(t.muted)
                    }
                    .padding(.bottom, 6)
                    if state.config.recentRepos.isEmpty {
                        Text("No recent repositories yet. Open a repo or a workspace above.")
                            .font(AppFont.body(12))
                            .foregroundStyle(t.muted)
                            .padding(.vertical, 14)
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 240), spacing: 16)], spacing: 0) {
                            ForEach(state.config.recentRepos, id: \.self) { repo in
                                Button {
                                    Task { await state.openRepoTab(repo) }
                                } label: {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(URL(fileURLWithPath: repo).lastPathComponent)
                                            .font(AppFont.body(12.5, weight: .semibold))
                                            .foregroundStyle(t.fg)
                                            .lineLimit(1)
                                        Text(repo)
                                            .font(AppFont.mono(10.5))
                                            .foregroundStyle(t.muted)
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 9)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }
                                }
                                .buttonStyle(AppRowButtonStyle())
                                .help(repo)
                            }
                        }
                    }
                }
            }
            .padding(32)
            .frame(maxWidth: 960)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(t.bg)
    }

    @ViewBuilder
    private func actionCard(number: String, title: String, subtitle: String, icon: String, active: Bool = false, action: @escaping () -> Void) -> some View {
        let t = state.theme
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(number)
                        .font(AppFont.mono(11))
                        .foregroundStyle(t.muted)
                    Spacer()
                    Image(systemName: icon)
                        .font(.system(size: 14, weight: .light))
                        .foregroundStyle(t.fg)
                }
                Text(title)
                    .font(AppFont.heading(15))
                    .tracking(-0.3)
                    .foregroundStyle(t.fg)
                Text(subtitle)
                    .font(AppFont.body(11.5))
                    .foregroundStyle(t.soft)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.top, 12)
            .padding(.bottom, 10)
            .frame(maxWidth: .infinity, minHeight: 120, alignment: .topLeading)
            .overlay(alignment: .top) {
                Rectangle().fill(active ? t.fg : t.lineStrong).frame(height: active ? 2 : 1)
            }
        }
        .buttonStyle(AppRowButtonStyle())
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
                    HStack(spacing: 6) {
                        TextField("Workspace name", text: $newName).appField()
                        Button("Add") {
                            guard !newName.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                            let ws = WorkspaceConfig(id: "ws-\(Date().timeIntervalSince1970)", name: newName.trimmingCharacters(in: .whitespaces))
                            var next = state.config
                            next.workspaces.append(ws)
                            state.saveConfig(next)
                            state.selectedWorkspaceId = ws.id
                            newName = ""; creating = false
                        }
                        .buttonStyle(AppButtonStyle(.primary))
                        .controlSize(.small)
                        .fixedSize()
                    }
                }

                AppHairline()

                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(state.config.workspaces) { ws in
                            let isSel = ws.id == selectedWs?.id
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(ws.name)
                                        .font(AppFont.body(12, weight: .semibold))
                                        .foregroundStyle(isSel ? t.fg : t.soft)
                                        .lineLimit(1)
                                        .truncationMode(.tail)
                                    Text("\(ws.repoPaths.count) repo(s)")
                                        .font(AppFont.mono(10))
                                        .foregroundStyle(t.muted)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 4)
                                Button {
                                    var next = state.config
                                    next.workspaces.removeAll { $0.id == ws.id }
                                    state.saveConfig(next)
                                    if state.selectedWorkspaceId == ws.id { state.selectedWorkspaceId = next.workspaces.first?.id }
                                } label: {
                                    Image(systemName: "trash").font(.system(size: 10.5, weight: .regular))
                                }
                                .buttonStyle(AppIconButtonStyle(size: 20, tint: t.danger))
                                .help("Delete workspace")
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background { AppRowBackground(selected: isSel) }
                            .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }
                            .contentShape(Rectangle())
                            .onTapGesture { state.selectedWorkspaceId = ws.id }
                        }
                    }
                }
            }
            .padding(12)
            .frame(minWidth: 220, idealWidth: 260, maxWidth: 320)
            .background(t.panel)

            VStack(alignment: .leading, spacing: 14) {
                if let ws = selectedWs {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .bottom) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(ws.name)
                                    .font(AppFont.heading(22))
                                    .tracking(-0.4)
                                    .foregroundStyle(t.fg)
                                    .lineLimit(1)
                                Text("\(ws.repoPaths.count) repositories in workspace")
                                    .font(AppFont.body(12))
                                    .foregroundStyle(t.soft)
                            }
                            Spacer()
                            workspaceActionButtons(ws)
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            Text(ws.name)
                                .font(AppFont.heading(22))
                                .tracking(-0.4)
                                .foregroundStyle(t.fg)
                                .lineLimit(1)
                            workspaceActionButtons(ws)
                        }
                    }

                    VStack(spacing: 0) {
                        AppHairline()
                        ScrollView {
                            LazyVStack(spacing: 0) {
                                ForEach(summaries) { s in
                                    HStack(spacing: 10) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(s.name)
                                                .font(AppFont.body(12.5, weight: .semibold))
                                                .foregroundStyle(t.fg)
                                                .lineLimit(1)
                                            Text(s.path)
                                                .font(AppFont.mono(10.5))
                                                .foregroundStyle(t.muted)
                                                .lineLimit(1)
                                                .truncationMode(.middle)
                                        }
                                        Spacer(minLength: 4)
                                        AppPill(s.branch ?? "detached", color: t.lineStrong, maxWidth: 140)
                                        HStack(spacing: 6) {
                                            AppStatusDot(color: s.dirtyCount > 0 ? t.warning : t.success)
                                            Text(s.dirtyCount > 0 ? "\(s.dirtyCount) dirty" : "Clean")
                                                .font(AppFont.body(11))
                                                .foregroundStyle(t.soft)
                                                .lineLimit(1)
                                        }
                                        .frame(width: 72, alignment: .leading)
                                        Text("↑\(s.ahead) ↓\(s.behind)")
                                            .font(AppFont.mono(11))
                                            .foregroundStyle(t.soft)
                                            .lineLimit(1)
                                            .frame(width: 60)
                                        Button("Open Tab") { Task { await state.openRepoTab(s.path) } }
                                            .controlSize(.small)
                                            .fixedSize()
                                    }
                                    .padding(.vertical, 8)
                                    .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }
                                }
                            }
                        }
                    }
                } else {
                    Text("Select or create a Workspace, or click Scan to discover Git repos in a folder.")
                        .font(AppFont.body(12))
                        .foregroundStyle(t.muted)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .padding(24)
            .frame(minWidth: 360, maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(t.bg)
            .task(id: "\(selectedWs?.id ?? "")-\(selectedWs?.repoPaths.count ?? 0)") {
                await reloadSummaries(selectedWs)
            }
        }
    }

    @ViewBuilder
    private func workspacesHeader(iconOnly: Bool) -> some View {
        HStack(spacing: 6) {
            AppLabel("Workspaces")
                .layoutPriority(-1)
            Spacer(minLength: 4)
            if iconOnly {
                Button { state.openWorkspaceOpen = true } label: { Image(systemName: "magnifyingglass") }
                    .buttonStyle(AppIconButtonStyle(size: 22))
                    .help("Scan a folder for Git repositories")
                Button { creating.toggle() } label: { Image(systemName: "plus") }
                    .buttonStyle(AppIconButtonStyle(active: creating, size: 22))
                    .help("New workspace")
            } else {
                Button("Scan") { state.openWorkspaceOpen = true }
                    .controlSize(.small)
                    .fixedSize()
                    .help("Scan a folder for Git repositories")
                Button("New") { creating.toggle() }
                    .buttonStyle(AppButtonStyle(.primary))
                    .controlSize(.small)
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
        .controlSize(.small)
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
        let depthOptions: [(Int, String)] = [2, 3, 4, 5, 6, 8].map { ($0, "Depth \($0)") }

        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    AppLabel("Open workspace")
                    Text("Recursive Git discovery")
                        .font(AppFont.heading(18))
                        .tracking(-0.4)
                        .foregroundStyle(t.fg)
                }
                Spacer()
                Button("Close") { state.openWorkspaceOpen = false }
                    .controlSize(.small)
            }

            HStack(spacing: 8) {
                TextField("Root directory to scan...", text: $rootPath).appField()
                Button("Browse...") {
                    if let dir = AppState.pickDirectory(title: "Select Root Folder to Scan") {
                        rootPath = dir
                        workspaceName = URL(fileURLWithPath: dir).lastPathComponent
                        Task { await runScan() }
                    }
                }
                .buttonStyle(AppButtonStyle(.primary))
                AppMenuPicker(selection: $maxDepth, options: depthOptions, width: 96)
                Button(scanning ? "Scanning..." : "Scan") { Task { await runScan() } }
                    .disabled(scanning || rootPath.isEmpty)
            }

            HStack(spacing: 8) {
                TextField("Workspace Name", text: $workspaceName).appField().frame(width: 200)
                Spacer()
                TextField("Filter repos...", text: $filterText).appField().frame(width: 180)
                Button("All") { selected = Set(repos.map(\.path)) }
                    .controlSize(.small)
                Button("Clear") { selected = [] }
                    .controlSize(.small)
            }

            VStack(spacing: 0) {
                AppHairline()
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(filtered) { repo in
                            let isSel = selected.contains(repo.path)
                            HStack(spacing: 10) {
                                ZStack {
                                    Rectangle().fill(isSel ? t.fg : Color.clear)
                                    Rectangle().strokeBorder(isSel ? t.fg : t.lineStrong, lineWidth: 1)
                                    if isSel {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 8, weight: .bold))
                                            .foregroundStyle(t.onFg)
                                    }
                                }
                                .frame(width: 13, height: 13)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(repo.name)
                                        .font(AppFont.body(12.5, weight: .semibold))
                                        .foregroundStyle(t.fg)
                                        .lineLimit(1)
                                    Text(repo.relativePath)
                                        .font(AppFont.mono(10.5))
                                        .foregroundStyle(t.muted)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                }
                                Spacer()
                                if repo.dirtyCount > 0 {
                                    HStack(spacing: 6) {
                                        AppStatusDot(color: t.warning)
                                        Text("\(repo.dirtyCount) dirty")
                                            .font(AppFont.body(10.5))
                                            .foregroundStyle(t.soft)
                                    }
                                }
                                AppPill(repo.branch ?? "HEAD", color: t.lineStrong, maxWidth: 140)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 8)
                            .background { AppRowBackground(selected: isSel) }
                            .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }
                            .contentShape(Rectangle())
                            .onTapGesture {
                                if isSel { selected.remove(repo.path) } else { selected.insert(repo.path) }
                            }
                        }
                    }
                }
            }
            .frame(maxHeight: .infinity)

            HStack {
                Text("\(selected.count) of \(repos.count) selected")
                    .font(AppFont.mono(11))
                    .foregroundStyle(t.soft)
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
                .buttonStyle(AppButtonStyle(.primary))
                .disabled(selected.isEmpty || scanning)
            }
        }
        .padding(20)
        .frame(minWidth: 520, idealWidth: 680, maxWidth: 860, minHeight: 420, idealHeight: 540, maxHeight: 720)
        .background(t.panel)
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
                VStack(alignment: .leading, spacing: 24) {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .bottom, spacing: 10) {
                            launchpadTitle(theme: t)
                            Spacer()
                            TextField("Filter PRs, issues, repos...", text: $filterText)
                                .appField()
                                .frame(width: 220)
                            Button(loading ? "Refreshing..." : "Refresh") {
                                Task { await load(paths: paths) }
                            }
                            .disabled(loading)
                        }
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(alignment: .bottom) {
                                launchpadTitle(theme: t)
                                Spacer()
                                Button(loading ? "Refreshing..." : "Refresh") {
                                    Task { await load(paths: paths) }
                                }
                                .disabled(loading)
                            }
                            TextField("Filter PRs, issues, repos...", text: $filterText)
                                .appField()
                        }
                    }

                    if let d = data {
                        let wip = d.wipRepos.filter { q.isEmpty || $0.name.localizedCaseInsensitiveContains(q) }
                        let prs = d.pullRequests.filter { q.isEmpty || $0.title.localizedCaseInsensitiveContains(q) || $0.repoName.localizedCaseInsensitiveContains(q) }
                        let issues = d.issues.filter { q.isEmpty || $0.title.localizedCaseInsensitiveContains(q) || $0.repoName.localizedCaseInsensitiveContains(q) }

                        VStack(alignment: .leading, spacing: 0) {
                            sectionHeader("Work in progress", count: wip.count, theme: t)
                            if wip.isEmpty {
                                emptyLine("All tracked repositories are clean.", theme: t)
                            } else {
                                ForEach(wip) { w in
                                    HStack(spacing: 10) {
                                        Text(w.name)
                                            .font(AppFont.body(12, weight: .semibold))
                                            .foregroundStyle(t.fg)
                                            .lineLimit(1)
                                        Text(w.branch ?? "detached")
                                            .font(AppFont.mono(11))
                                            .foregroundStyle(t.soft)
                                            .lineLimit(1)
                                        Spacer(minLength: 4)
                                        if w.dirtyCount > 0 {
                                            HStack(spacing: 6) {
                                                AppStatusDot(color: t.warning)
                                                Text("\(w.dirtyCount) dirty")
                                                    .font(AppFont.body(11))
                                                    .foregroundStyle(t.soft)
                                                    .lineLimit(1)
                                            }
                                            .fixedSize()
                                        }
                                        Button("Open") { Task { await state.openRepoTab(w.path) } }
                                            .controlSize(.small)
                                            .fixedSize()
                                    }
                                    .padding(.vertical, 8)
                                    .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }
                                }
                            }
                        }

                        if sideBySide {
                            HStack(alignment: .top, spacing: 24) {
                                prBox(prs: prs, theme: t)
                                issuesBox(issues: issues, theme: t)
                            }
                        } else {
                            VStack(alignment: .leading, spacing: 24) {
                                prBox(prs: prs, theme: t)
                                issuesBox(issues: issues, theme: t)
                            }
                        }
                    }
                }
                .padding(28)
            }
        }
        .background(t.bg)
        .task { await load(paths: paths) }
    }

    @ViewBuilder
    private func launchpadTitle(theme t: AppTheme) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            AppLabel("Pull requests, issues & WIP")
            Text("LAUNCHPAD")
                .font(.system(size: 32, weight: .bold))
                .tracking(-0.6)
                .foregroundStyle(t.fg)
        }
    }

    @ViewBuilder
    private func sectionHeader(_ title: String, count: Int, theme t: AppTheme) -> some View {
        AppSectionHeader(title) {
            Text("\(count)")
                .font(AppFont.mono(10.5))
                .foregroundStyle(t.muted)
        }
        .padding(.bottom, 4)
    }

    @ViewBuilder
    private func emptyLine(_ text: String, theme t: AppTheme) -> some View {
        Text(text)
            .font(AppFont.body(12))
            .foregroundStyle(t.muted)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 10)
    }

    @ViewBuilder
    private func prBox(prs: [ForgePullRequest], theme t: AppTheme) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader("Open pull requests", count: prs.count, theme: t)
            if prs.isEmpty {
                emptyLine("No open pull requests.", theme: t)
            } else {
                ForEach(prs) { pr in
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text("#\(pr.number)")
                                    .font(AppFont.mono(11))
                                    .foregroundStyle(t.muted)
                                    .fixedSize()
                                Text(pr.title)
                                    .font(AppFont.body(12, weight: .semibold))
                                    .foregroundStyle(t.fg)
                                    .lineLimit(1)
                            }
                            Text("\(pr.repoName) · \(pr.sourceBranch) → \(pr.targetBranch)")
                                .font(AppFont.mono(10.5))
                                .foregroundStyle(t.muted)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        Button("Checkout") {
                            Task {
                                _ = try? await ForgeService.checkoutPullRequest(repoPath: pr.repoPath, prNumber: pr.number, sourceBranch: pr.sourceBranch)
                                await state.openRepoTab(pr.repoPath)
                            }
                        }
                        .controlSize(.small)
                        .fixedSize()
                    }
                    .padding(.vertical, 8)
                    .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func issuesBox(issues: [ForgeIssue], theme t: AppTheme) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader("Open issues", count: issues.count, theme: t)
            if issues.isEmpty {
                emptyLine("No open issues.", theme: t)
            } else {
                ForEach(issues) { iss in
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text("#\(iss.number)")
                                    .font(AppFont.mono(11))
                                    .foregroundStyle(t.muted)
                                    .fixedSize()
                                Text(iss.title)
                                    .font(AppFont.body(12, weight: .semibold))
                                    .foregroundStyle(t.fg)
                                    .lineLimit(1)
                            }
                            Text("\(iss.repoName) · \(iss.author)")
                                .font(AppFont.body(11))
                                .foregroundStyle(t.muted)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        if let url = URL(string: iss.url) {
                            Button("Open") { NSWorkspace.shared.open(url) }
                                .controlSize(.small)
                                .fixedSize()
                        }
                    }
                    .padding(.vertical, 8)
                    .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func load(paths: [String]) async {
        loading = true
        data = await ForgeService.getLaunchpadSummary(repoPaths: paths, accounts: state.config.forgeAccounts)
        loading = false
    }
}

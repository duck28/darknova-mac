import SwiftUI
import AppKit

public struct SettingsSheet: View {
    @Environment(AppState.self) private var state
    @State private var selectedTab = "profiles"
    @State private var fProvider: ForgeProvider = .github
    @State private var fHost = "github.com"
    @State private var fLabel = ""
    @State private var fToken = ""
    @State private var aiTestResult = ""

    public init() {}

    public var body: some View {
        let t = state.theme
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    AppLabel("Preferences & integrations")
                    Text("Settings")
                        .font(AppFont.heading(20))
                        .tracking(-0.4)
                        .foregroundStyle(t.fg)
                }
                Spacer()
                Button("Done") { state.settingsOpen = false }
                    .buttonStyle(AppButtonStyle(.primary))
                    .controlSize(.small)
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, 6)

            AppTabBar(selection: $selectedTab, tabs: [
                ("profiles", "Profiles"),
                ("forges", "Git Forges"),
                ("ai", "AI Commits"),
                ("appearance", "Appearance")
            ])
            .padding(.horizontal, 20)
            .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }

            Group {
                switch selectedTab {
                case "forges":
                    forgesTab
                case "ai":
                    aiTab
                case "appearance":
                    appearanceTab
                default:
                    profilesTab
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(minWidth: 560, idealWidth: 760, maxWidth: 920, minHeight: 440, idealHeight: 580, maxHeight: 760)
        .background(t.panel)
        .onAppear { selectedTab = state.settingsTab }
    }

    private var profilesTab: some View {
        let t = state.theme
        guard let active = state.activeProfile else { return AnyView(EmptyView()) }
        let avatarOptions: [(AvatarKind, String)] = [
            (.creature, "Sea Creatures"),
            (.photo, "Custom Photo"),
            (.initials, "Initials")
        ]

        return AnyView(
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        AppLabel("Git profiles")
                        Spacer()
                        Button("New Profile") {
                            let idx = state.config.profiles.count
                            let p = ProfileConfig(
                                id: "prof-\(Date().timeIntervalSince1970)",
                                name: "Profile \(idx + 1)",
                                avatarColor: profileColorSwatches[idx % profileColorSwatches.count],
                                avatarType: .creature,
                                avatarCreature: seaCreaturesList[idx % seaCreaturesList.count].id
                            )
                            var next = state.config
                            next.profiles.append(p)
                            next.activeProfileId = p.id
                            state.saveConfig(next)
                        }
                        .buttonStyle(AppButtonStyle(.primary))
                        .controlSize(.small)
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(state.config.profiles) { p in
                                let isActive = p.id == active.id
                                Button {
                                    var next = state.config
                                    next.activeProfileId = p.id
                                    state.saveConfig(next)
                                } label: {
                                    HStack(spacing: 6) {
                                        ProfileAvatarView(profile: p, size: 14)
                                        Text(p.name)
                                    }
                                }
                                .buttonStyle(AppButtonStyle(isActive ? AppButtonKind.primary : AppButtonKind.ghost))
                                .controlSize(.small)
                            }
                        }
                    }

                    // Avatar: sea creature, photo or initials
                    VStack(alignment: .leading, spacing: 12) {
                        AppSectionHeader("Profile avatar")
                        HStack(spacing: 14) {
                            ProfileAvatarView(profile: active, size: 46)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(active.name)
                                    .font(AppFont.heading(14))
                                    .foregroundStyle(t.fg)
                                Text("Choose a minimalist sea creature, upload a custom photo, or use initials.")
                                    .font(AppFont.body(11))
                                    .foregroundStyle(t.muted)
                            }
                            Spacer()
                            AppSegmented(
                                selection: Binding(
                                    get: { active.avatarType },
                                    set: { newKind in updateProfile(active) { $0.avatarType = newKind } }
                                ),
                                options: avatarOptions
                            )
                            .frame(width: 330)
                        }

                        HStack(spacing: 8) {
                            AppLabel("Badge colour")
                            ForEach(profileColorSwatches, id: \.self) { hex in
                                let isSel = active.avatarColor == hex
                                Rectangle()
                                    .fill(Color(hex: hex))
                                    .frame(width: 18, height: 18)
                                    .padding(2)
                                    .overlay {
                                        Rectangle().strokeBorder(isSel ? t.fg : Color.clear, lineWidth: 1)
                                    }
                                    .contentShape(Rectangle())
                                    .onTapGesture { updateProfile(active) { $0.avatarColor = hex } }
                            }
                        }

                        if active.avatarType == .creature {
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 8)], spacing: 8) {
                                ForEach(seaCreaturesList) { creature in
                                    let isSel = active.avatarCreature == creature.id
                                    VStack(spacing: 6) {
                                        ZStack {
                                            Rectangle().fill(Color(hex: active.avatarColor)).frame(width: 28, height: 28)
                                            SeaCreatureGlyphView(creatureId: creature.id, size: 22)
                                        }
                                        Text(creature.label)
                                            .font(AppFont.body(10.5))
                                            .foregroundStyle(isSel ? t.fg : t.soft)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(8)
                                    .background(isSel ? t.selection : Color.clear)
                                    .overlay {
                                        Rectangle().strokeBorder(isSel ? t.fg : t.line, lineWidth: 1)
                                    }
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        updateProfile(active) { $0.avatarType = .creature; $0.avatarCreature = creature.id }
                                    }
                                }
                            }
                        } else if active.avatarType == .photo {
                            HStack(spacing: 8) {
                                Button("Upload Photo...") {
                                    if let url = AppState.pickFile(title: "Choose Profile Avatar Image", allowedExtensions: ["png", "jpg", "jpeg", "webp", "gif", "svg"]) {
                                        do {
                                            let dataUrl = try ConfigStore.importAvatarPhoto(fileURL: url)
                                            updateProfile(active) { $0.avatarType = .photo; $0.avatarPhoto = dataUrl }
                                            state.toast("success", "Uploaded profile photo")
                                        } catch { state.toast("error", error.localizedDescription) }
                                    }
                                }
                                .buttonStyle(AppButtonStyle(.primary))
                                if !active.avatarPhoto.isEmpty {
                                    Button("Remove Photo") {
                                        updateProfile(active) { $0.avatarPhoto = ""; $0.avatarType = .creature }
                                    }
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        AppSectionHeader("Identity & signing")
                        labeledField("Profile label", text: Binding(get: { active.name }, set: { v in updateProfile(active) { $0.name = v } }))
                        labeledField("Git author name (user.name)", text: Binding(get: { active.gitName }, set: { v in updateProfile(active) { $0.gitName = v } }))
                        labeledField("Git author email (user.email)", text: Binding(get: { active.gitEmail }, set: { v in updateProfile(active) { $0.gitEmail = v } }))
                        labeledField("SSH private key path", text: Binding(get: { active.sshKeyPath }, set: { v in updateProfile(active) { $0.sshKeyPath = v } }))
                        labeledField("GPG / SSH signing key ID", text: Binding(get: { active.gpgKeyId }, set: { v in updateProfile(active) { $0.gpgKeyId = v } }))
                        Toggle("Sign commits by default (-S)", isOn: Binding(get: { active.signCommits }, set: { v in updateProfile(active) { $0.signCommits = v } }))
                            .font(AppFont.body(12))
                    }
                }
            }
        )
    }

    private func labeledField(_ label: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            AppLabel(label)
            TextField(label, text: text)
                .appField()
        }
    }

    private func updateProfile(_ prof: ProfileConfig, mutate: (inout ProfileConfig) -> Void) {
        var next = state.config
        if let idx = next.profiles.firstIndex(where: { $0.id == prof.id }) {
            mutate(&next.profiles[idx])
            state.saveConfig(next)
        }
    }

    private var forgesTab: some View {
        let t = state.theme
        let providerOptions: [(ForgeProvider, String)] = [
            (.github, "GitHub"),
            (.gitlab, "GitLab"),
            (.gitea, "Gitea")
        ]

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                AppLabel("Git forge accounts")
                Spacer()
                Button("Import from gh CLI") {
                    Task {
                        do {
                            fToken = try await ForgeService.detectGhCliToken()
                            fProvider = .github; fHost = "github.com"; fLabel = "GitHub (gh CLI)"
                            state.toast("success", "Imported token from gh CLI")
                        } catch { state.toast("error", error.localizedDescription) }
                    }
                }
                .controlSize(.small)
            }
            HStack(spacing: 8) {
                AppMenuPicker(selection: $fProvider, options: providerOptions, width: 110)
                TextField("Host", text: $fHost).appField()
                TextField("Label", text: $fLabel).appField()
                SecureField("Access Token", text: $fToken).appField()
                Button("Add") {
                    guard !fToken.isEmpty else { return }
                    var next = state.config
                    next.forgeAccounts.append(ForgeAccount(id: "fg-\(Date().timeIntervalSince1970)", provider: fProvider, label: fLabel.isEmpty ? fProvider.rawValue : fLabel, host: fHost, token: fToken))
                    state.saveConfig(next)
                    fLabel = ""; fToken = ""
                }
                .buttonStyle(AppButtonStyle(.primary))
            }

            VStack(spacing: 0) {
                AppHairline()
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(state.config.forgeAccounts) { acc in
                            HStack(spacing: 10) {
                                Text(acc.label)
                                    .font(AppFont.body(12.5, weight: .semibold))
                                    .foregroundStyle(t.fg)
                                    .lineLimit(1)
                                AppBadge(acc.provider.rawValue, color: t.soft)
                                Spacer()
                                Text(acc.host)
                                    .font(AppFont.mono(11))
                                    .foregroundStyle(t.muted)
                                    .lineLimit(1)
                                Button("Remove") {
                                    var next = state.config
                                    next.forgeAccounts.removeAll { $0.id == acc.id }
                                    state.saveConfig(next)
                                }
                                .buttonStyle(AppButtonStyle(.danger))
                                .controlSize(.small)
                            }
                            .padding(.vertical, 8)
                            .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }
                        }
                    }
                }
            }
        }
    }

    private var aiTab: some View {
        @Bindable var bState = state
        let t = state.theme
        let providerOptions: [(AiProvider, String)] = AiProvider.allCases.map { ($0, $0.rawValue.capitalized) }

        return VStack(alignment: .leading, spacing: 12) {
            AppLabel("AI commit messages — local Ollama or bring your own key")
            AppSegmented(selection: $bState.config.aiConfig.provider, options: providerOptions)
            labeledField("Base URL", text: $bState.config.aiConfig.baseUrl)
            labeledField("Model", text: $bState.config.aiConfig.model)
            VStack(alignment: .leading, spacing: 5) {
                AppLabel("API key (optional for Ollama)")
                SecureField("API key", text: $bState.config.aiConfig.apiKey)
                    .appField()
            }
            HStack(spacing: 8) {
                Button("Test Connection") {
                    Task {
                        do { aiTestResult = try await AiCommitService.testConnection(ai: state.config.aiConfig) }
                        catch { aiTestResult = error.localizedDescription }
                    }
                }
                Button("Save") { state.saveConfig(state.config); state.toast("success", "Saved AI settings") }
                    .buttonStyle(AppButtonStyle(.primary))
                Text(aiTestResult)
                    .font(AppFont.mono(11))
                    .foregroundStyle(t.soft)
                    .lineLimit(2)
            }
            Spacer()
        }
    }

    private var appearanceTab: some View {
        let t = state.theme
        return VStack(alignment: .leading, spacing: 14) {
            AppLabel("Theme")
            HStack(spacing: 10) {
                ForEach(ThemeName.allCases, id: \.self) { th in
                    let isSel = state.config.theme == th
                    Button {
                        state.setTheme(th)
                    } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            themePreview(th)
                            HStack {
                                Text(th.displayName)
                                    .font(AppFont.body(12.5, weight: .semibold))
                                    .foregroundStyle(t.fg)
                                Spacer()
                                if isSel {
                                    AppStatusDot(color: t.fg)
                                }
                            }
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(isSel ? t.selection : Color.clear)
                        .overlay {
                            Rectangle().strokeBorder(isSel ? t.fg : t.line, lineWidth: 1)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            Text("System follows the macOS appearance. Dark is the default.")
                .font(AppFont.body(11))
                .foregroundStyle(t.muted)
            Spacer()
        }
    }

    /// Small square swatch: background with a foreground bar, split for System.
    private func themePreview(_ name: ThemeName) -> some View {
        let dark = AppTheme.dark
        let light = AppTheme.light
        return HStack(spacing: 0) {
            if name != .light {
                ZStack(alignment: .topLeading) {
                    Rectangle().fill(dark.bg)
                    Rectangle().fill(dark.fg).frame(width: 22, height: 4).padding(8)
                }
            }
            if name != .dark {
                ZStack(alignment: .topLeading) {
                    Rectangle().fill(light.bg)
                    Rectangle().fill(light.fg).frame(width: 22, height: 4).padding(8)
                }
            }
        }
        .frame(height: 48)
        .overlay {
            Rectangle().strokeBorder(state.theme.lineStrong, lineWidth: 1)
        }
    }
}

public struct PatchSheet: View {
    @Environment(AppState.self) private var state
    @State private var tab = "create"
    @State private var source = "all"
    @State private var patchText = ""
    @State private var applyText = ""
    @State private var threeWay = true

    public init() {}

    public var body: some View {
        let t = state.theme
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    AppLabel("Patches")
                    Text("Share & apply")
                        .font(AppFont.heading(18))
                        .tracking(-0.4)
                        .foregroundStyle(t.fg)
                }
                Spacer()
                AppSegmented(selection: $tab, options: [("create", "Create & Share"), ("apply", "Apply Patch")])
                    .frame(width: 280)
                Button("Close") { state.patchSheetOpen = false }
                    .controlSize(.small)
            }
            if tab == "create" {
                HStack(spacing: 8) {
                    AppSegmented(selection: $source, options: [("all", "All WIP"), ("staged", "Staged"), ("unstaged", "Unstaged")])
                    Button("Copy") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(patchText, forType: .string)
                        state.toast("info", "Patch copied")
                    }
                }
                TextEditor(text: .constant(patchText))
                    .font(AppFont.mono(11.5))
                    .appEditor()
                    .task(id: source) {
                        guard let repo = state.activeRepoPath else { return }
                        patchText = (try? await GitService.createPatch(repoPath: repo, source: source).content) ?? ""
                    }
            } else {
                TextEditor(text: $applyText)
                    .font(AppFont.mono(11.5))
                    .appEditor()
                HStack {
                    Toggle("3-way merge fallback (--3way)", isOn: $threeWay)
                        .font(AppFont.body(12))
                    Spacer()
                    Button("Apply Patch") {
                        Task {
                            guard let repo = state.activeRepoPath else { return }
                            do {
                                let msg = try await GitService.applyPatch(repoPath: repo, patchContent: applyText, threeWay: threeWay)
                                await state.refreshCore()
                                state.toast("success", msg)
                                state.patchSheetOpen = false
                            } catch { state.toast("error", error.localizedDescription) }
                        }
                    }
                    .buttonStyle(AppButtonStyle(.primary))
                }
            }
        }
        .padding(20)
        .frame(minWidth: 520, idealWidth: 680, maxWidth: 880, minHeight: 400, idealHeight: 500, maxHeight: 720)
        .background(t.panel)
        .onAppear { tab = state.patchInitialMode }
    }
}

public struct CommandPaletteSheet: View {
    @Environment(AppState.self) private var state
    @State private var query = ""

    public init() {}

    public var body: some View {
        let t = state.theme
        let branches = state.branches.filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) }.prefix(25)

        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "command")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(t.muted)
                TextField("Type a command, branch, or repository...", text: $query)
                    .textFieldStyle(.plain)
                    .font(AppFont.body(14))
            }
            .padding(.horizontal, 14)
            .frame(height: 44)
            .overlay(alignment: .bottom) { Rectangle().fill(t.lineStrong).frame(height: 1) }

            ScrollView {
                LazyVStack(spacing: 0) {
                    if state.activeRepoPath != nil && matches("Git: Fetch All Remotes") {
                        paletteRow("Git", "Fetch All Remotes") {
                            state.commandPaletteOpen = false
                            Task { _ = try? await GitService.fetchAll(repoPath: state.activeRepoPath!, profile: state.activeProfile); await state.refreshCore() }
                        }
                    }
                    if matches("Workspace: Open Folder & Discover Git Repos") {
                        paletteRow("Workspace", "Open Folder & Discover Git Repos") {
                            state.commandPaletteOpen = false
                            state.openWorkspaceOpen = true
                        }
                    }
                    if matches("Navigation: Launchpad") {
                        paletteRow("Navigation", "Launchpad") { state.commandPaletteOpen = false; state.mainView = .launchpad }
                    }
                    if matches("Navigation: Workspaces") {
                        paletteRow("Navigation", "Workspaces") { state.commandPaletteOpen = false; state.mainView = .workspaces }
                    }
                    if matches("View: Toggle Terminal Drawer") {
                        paletteRow("View", "Toggle Terminal Drawer") { state.commandPaletteOpen = false; state.terminalOpen.toggle() }
                    }
                    if matches("Preferences & Profiles") {
                        paletteRow("Settings", "Preferences & Profiles") { state.commandPaletteOpen = false; state.settingsOpen = true }
                    }
                    ForEach(branches) { b in
                        paletteRow("Checkout", b.name, mono: true) {
                            state.commandPaletteOpen = false
                            Task {
                                await state.runRecordedMutatingAction(label: "Checkout \(b.name)") {
                                    try await GitService.checkoutTarget(repoPath: state.activeRepoPath!, target: b.name)
                                }
                            }
                        }
                    }
                }
            }
        }
        .frame(minWidth: 420, idealWidth: 520, maxWidth: 680, minHeight: 300, idealHeight: 380, maxHeight: 560)
        .background(t.panel)
    }

    private func matches(_ title: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespaces)
        return q.isEmpty || title.localizedCaseInsensitiveContains(q)
    }

    private func paletteRow(_ category: String, _ title: String, mono: Bool = false, action: @escaping () -> Void) -> some View {
        let t = state.theme
        return Button(action: action) {
            HStack(spacing: 12) {
                Text(category)
                    .font(AppFont.label)
                    .textCase(.uppercase)
                    .tracking(1.4)
                    .foregroundStyle(t.muted)
                    .frame(width: 92, alignment: .leading)
                Text(title)
                    .font(mono ? AppFont.mono(12) : AppFont.body(12.5))
                    .foregroundStyle(t.fg)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .frame(height: 32)
            .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }
        }
        .buttonStyle(AppRowButtonStyle())
    }
}

public struct ActionDialogSheet: View {
    @Environment(AppState.self) private var state
    public let sheet: ActiveActionSheet
    @State private var primary = ""
    @State private var secondary = ""
    @State private var message = ""
    @State private var checked = true
    @State private var gfKind = "feature"

    public var body: some View {
        let t = state.theme
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(AppFont.heading(18))
                .tracking(-0.4)
                .foregroundStyle(t.fg)
            switch sheet {
            case .branch:
                TextField("Branch name (e.g. feature/auth)", text: $primary).appField()
                Toggle("Checkout branch immediately", isOn: $checked)
            case .tag:
                TextField("Tag name (e.g. v1.0.0)", text: $primary).appField()
                TextField("Annotation message (optional)", text: $message).appField()
            case .stash:
                TextField("Stash message (optional)", text: $message).appField()
                Toggle("Include untracked files (-u)", isOn: $checked)
            case .remote:
                TextField("Remote name (e.g. upstream)", text: $primary).appField()
                TextField("Remote URL", text: $secondary).appField()
            case .worktree:
                HStack(spacing: 8) {
                    TextField("Worktree directory path", text: $secondary).appField()
                    Button("Browse") { if let d = AppState.pickDirectory() { secondary = d } }
                }
                TextField("Branch name", text: $primary).appField()
                Toggle("Create new branch (-b)", isOn: $checked)
            case .submodule:
                TextField("Submodule Git URL", text: $secondary).appField()
                TextField("Relative path", text: $primary).appField()
            case .gitflowInit:
                Text("Initialize GitFlow with main/develop branches & feature/release/hotfix prefixes.")
                    .font(AppFont.body(12))
                    .foregroundStyle(t.soft)
            case .gitflowStart:
                AppSegmented(selection: $gfKind, options: [("feature", "Feature"), ("release", "Release"), ("hotfix", "Hotfix")])
                TextField("Branch name", text: $primary).appField()
            }
            HStack(spacing: 8) {
                Spacer()
                Button("Cancel") { state.actionSheet = nil }
                    .keyboardShortcut(.cancelAction)
                Button("Confirm") { submit() }
                    .buttonStyle(AppButtonStyle(.primary))
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.top, 4)
        }
        .font(AppFont.body(12))
        .padding(22)
        .frame(minWidth: 360, idealWidth: 420, maxWidth: 520)
        .background(t.panel)
    }

    private var title: String {
        switch sheet {
        case .branch: return "Create Branch"
        case .tag: return "Create Tag"
        case .stash: return "Stash Working Changes"
        case .remote: return "Add Remote"
        case .worktree: return "Add Git Worktree"
        case .submodule: return "Add Submodule"
        case .gitflowInit: return "Initialize GitFlow"
        case .gitflowStart: return "Start GitFlow Branch"
        }
    }

    private func submit() {
        Task {
            guard let repo = state.activeRepoPath else { return }
            do {
                switch sheet {
                case .branch(let sp): _ = try await GitService.createBranch(repoPath: repo, name: primary, startPoint: sp, checkout: checked)
                case .tag(let sha): _ = try await GitService.createTag(repoPath: repo, name: primary, target: sha, message: message, profile: state.activeProfile)
                case .stash: _ = try await GitService.createStash(repoPath: repo, message: message, includeUntracked: checked, profile: state.activeProfile)
                case .remote: _ = try await GitService.addRemote(repoPath: repo, name: primary, url: secondary)
                case .worktree: _ = try await GitService.addWorktree(repoPath: repo, path: secondary, branch: primary, createNewBranch: checked)
                case .submodule: _ = try await GitService.addSubmodule(repoPath: repo, url: secondary, path: primary)
                case .gitflowInit: _ = try await GitService.initGitFlow(repoPath: repo, cfg: GitFlowConfig(initialized: true), profile: state.activeProfile)
                case .gitflowStart: _ = try await GitService.gitFlowStart(repoPath: repo, kind: gfKind, name: primary)
                }
                await state.refreshCore()
                state.actionSheet = nil
                state.toast("success", "\(title) completed")
            } catch { state.toast("error", error.localizedDescription) }
        }
    }
}

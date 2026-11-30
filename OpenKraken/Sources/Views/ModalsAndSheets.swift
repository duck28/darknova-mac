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
        VStack(spacing: 0) {
            HStack {
                Text("OpenKraken Preferences & Integrations").font(.system(size: 14, weight: .semibold))
                Spacer()
                Button("Done") { state.settingsOpen = false }
            }
            .padding(14).background(t.bgChrome)

            TabView(selection: $selectedTab) {
                profilesTab.tabItem { Label("Profiles", systemImage: "person.crop.circle") }.tag("profiles")
                forgesTab.tabItem { Label("Git Forges", systemImage: "key") }.tag("forges")
                aiTab.tabItem { Label("AI Commits", systemImage: "sparkles") }.tag("ai")
                appearanceTab.tabItem { Label("Appearance", systemImage: "paintpalette") }.tag("appearance")
            }
            .padding(16)
        }
        .frame(minWidth: 560, idealWidth: 760, maxWidth: 920, minHeight: 440, idealHeight: 580, maxHeight: 760)
        .onAppear { selectedTab = state.settingsTab }
    }

    private var profilesTab: some View {
        let t = state.theme
        guard let active = state.activeProfile else { return AnyView(EmptyView()) }

        return AnyView(
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("Git Profiles").font(.system(size: 14, weight: .semibold))
                        Spacer()
                        Button("+ New Profile") {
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
                        .buttonStyle(.borderedProminent).tint(t.accentTeal)
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(state.config.profiles) { p in
                                Button {
                                    var next = state.config
                                    next.activeProfileId = p.id
                                    state.saveConfig(next)
                                } label: {
                                    HStack(spacing: 6) {
                                        ProfileAvatarView(profile: p, size: 16)
                                        Text(p.name)
                                    }
                                }
                                .buttonStyle(.bordered)
                                .tint(p.id == active.id ? t.accentTeal : .gray)
                            }
                        }
                    }

                    // Avatar & Sea Creature / Photo Picker
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 12) {
                            ProfileAvatarView(profile: active, size: 46)
                            VStack(alignment: .leading) {
                                Text("Profile Avatar").font(.system(size: 12.5, weight: .semibold))
                                Text("Choose a minimalist sea creature, upload a custom photo, or use initials.")
                                    .font(.system(size: 11)).foregroundStyle(t.textMuted)
                            }
                            Spacer()
                            Picker("", selection: Binding(
                                get: { active.avatarType },
                                set: { newKind in updateProfile(active) { $0.avatarType = newKind } }
                            )) {
                                Text("Sea Creatures").tag(AvatarKind.creature)
                                Text("Custom Photo").tag(AvatarKind.photo)
                                Text("Initials").tag(AvatarKind.initials)
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 270)
                        }

                        HStack(spacing: 8) {
                            Text("Badge Color:").font(.system(size: 11)).foregroundStyle(t.textSecondary)
                            ForEach(profileColorSwatches, id: \.self) { hex in
                                Circle()
                                    .fill(Color(hex: hex))
                                    .frame(width: 20, height: 20)
                                    .overlay(Circle().stroke(active.avatarColor == hex ? Color.white : .clear, lineWidth: 2))
                                    .onTapGesture { updateProfile(active) { $0.avatarColor = hex } }
                            }
                        }

                        if active.avatarType == .creature {
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 8)], spacing: 8) {
                                ForEach(seaCreaturesList) { creature in
                                    let isSel = active.avatarCreature == creature.id
                                    VStack(spacing: 4) {
                                        ZStack {
                                            Circle().fill(Color(hex: active.avatarColor)).frame(width: 28, height: 28)
                                            SeaCreatureGlyphView(creatureId: creature.id, size: 22)
                                        }
                                        Text(creature.label).font(.system(size: 10.5))
                                    }
                                    .frame(maxWidth: .infinity).padding(6)
                                    .background(isSel ? t.accentTeal.opacity(0.16) : t.bgElevated)
                                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(isSel ? t.accentTeal : t.borderDefault, lineWidth: 1))
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                    .onTapGesture {
                                        updateProfile(active) { $0.avatarType = .creature; $0.avatarCreature = creature.id }
                                    }
                                }
                            }
                        } else if active.avatarType == .photo {
                            HStack {
                                Button("Upload Photo...") {
                                    if let url = AppState.pickFile(title: "Choose Profile Avatar Image", allowedExtensions: ["png", "jpg", "jpeg", "webp", "gif", "svg"]) {
                                        do {
                                            let dataUrl = try ConfigStore.importAvatarPhoto(fileURL: url)
                                            updateProfile(active) { $0.avatarType = .photo; $0.avatarPhoto = dataUrl }
                                            state.toast("success", "Uploaded profile photo")
                                        } catch { state.toast("error", error.localizedDescription) }
                                    }
                                }
                                .buttonStyle(.borderedProminent).tint(t.accentTeal)
                                if !active.avatarPhoto.isEmpty {
                                    Button("Remove Photo") {
                                        updateProfile(active) { $0.avatarPhoto = ""; $0.avatarType = .creature }
                                    }
                                }
                            }
                        }
                    }
                    .padding(12).background(t.bgSidebar).clipShape(RoundedRectangle(cornerRadius: 8))

                    Group {
                        TextField("Profile Label", text: Binding(get: { active.name }, set: { v in updateProfile(active) { $0.name = v } }))
                        TextField("Git Author Name (user.name)", text: Binding(get: { active.gitName }, set: { v in updateProfile(active) { $0.gitName = v } }))
                        TextField("Git Author Email (user.email)", text: Binding(get: { active.gitEmail }, set: { v in updateProfile(active) { $0.gitEmail = v } }))
                        TextField("SSH Private Key Path", text: Binding(get: { active.sshKeyPath }, set: { v in updateProfile(active) { $0.sshKeyPath = v } }))
                        TextField("GPG / SSH Signing Key ID", text: Binding(get: { active.gpgKeyId }, set: { v in updateProfile(active) { $0.gpgKeyId = v } }))
                        Toggle("Sign commits by default (-S)", isOn: Binding(get: { active.signCommits }, set: { v in updateProfile(active) { $0.signCommits = v } }))
                    }
                    .textFieldStyle(.roundedBorder)
                }
            }
        )
    }

    private func updateProfile(_ prof: ProfileConfig, mutate: (inout ProfileConfig) -> Void) {
        var next = state.config
        if let idx = next.profiles.firstIndex(where: { $0.id == prof.id }) {
            mutate(&next.profiles[idx])
            state.saveConfig(next)
        }
    }

    private var forgesTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Git Forge Accounts").font(.system(size: 14, weight: .semibold))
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
            }
            HStack {
                Picker("", selection: $fProvider) {
                    Text("GitHub").tag(ForgeProvider.github)
                    Text("GitLab").tag(ForgeProvider.gitlab)
                    Text("Gitea").tag(ForgeProvider.gitea)
                }.frame(width: 110)
                TextField("Host", text: $fHost).textFieldStyle(.roundedBorder)
                TextField("Label", text: $fLabel).textFieldStyle(.roundedBorder)
                SecureField("Access Token", text: $fToken).textFieldStyle(.roundedBorder)
                Button("Add") {
                    guard !fToken.isEmpty else { return }
                    var next = state.config
                    next.forgeAccounts.append(ForgeAccount(id: "fg-\(Date().timeIntervalSince1970)", provider: fProvider, label: fLabel.isEmpty ? fProvider.rawValue : fLabel, host: fHost, token: fToken))
                    state.saveConfig(next)
                    fLabel = ""; fToken = ""
                }
            }
            List(state.config.forgeAccounts) { acc in
                HStack {
                    Text(acc.label).font(.system(size: 12.5, weight: .semibold))
                    Text(acc.provider.rawValue.uppercased()).font(.system(size: 10)).foregroundStyle(.teal)
                    Spacer()
                    Text(acc.host).foregroundStyle(.secondary)
                    Button("Remove") {
                        var next = state.config
                        next.forgeAccounts.removeAll { $0.id == acc.id }
                        state.saveConfig(next)
                    }
                }
            }
        }
    }

    private var aiTab: some View {
        @Bindable var bState = state
        return VStack(alignment: .leading, spacing: 10) {
            Text("AI Commit Message Generation (Local Ollama / BYO Key)").font(.system(size: 14, weight: .semibold))
            Picker("Provider", selection: $bState.config.aiConfig.provider) {
                ForEach(AiProvider.allCases, id: \.self) { p in Text(p.rawValue.capitalized).tag(p) }
            }.pickerStyle(.segmented)
            TextField("Base URL", text: $bState.config.aiConfig.baseUrl).textFieldStyle(.roundedBorder)
            TextField("Model", text: $bState.config.aiConfig.model).textFieldStyle(.roundedBorder)
            SecureField("API Key (optional for Ollama)", text: $bState.config.aiConfig.apiKey).textFieldStyle(.roundedBorder)
            HStack {
                Button("Test Connection") {
                    Task {
                        do { aiTestResult = try await AiCommitService.testConnection(ai: state.config.aiConfig) }
                        catch { aiTestResult = error.localizedDescription }
                    }
                }
                Button("Save") { state.saveConfig(state.config); state.toast("success", "Saved AI settings") }
                    .buttonStyle(.borderedProminent).tint(state.theme.accentTeal)
                Text(aiTestResult).font(.system(size: 11)).foregroundStyle(.secondary)
            }
            Spacer()
        }
    }

    private var appearanceTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Theme").font(.system(size: 14, weight: .semibold))
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(ThemeName.allCases, id: \.self) { th in
                    Button {
                        state.setTheme(th)
                    } label: {
                        HStack {
                            Text(th.displayName).font(.system(size: 12.5, weight: .semibold))
                            Spacer()
                            if state.config.theme == th { Image(systemName: "checkmark.circle.fill").foregroundStyle(state.theme.accentTeal) }
                        }
                        .padding(12)
                        .background(state.theme.bgElevated)
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(state.config.theme == th ? state.theme.accentTeal : state.theme.borderDefault, lineWidth: 1))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                    .buttonStyle(.plain)
                }
            }
            Spacer()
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
        VStack(spacing: 12) {
            HStack {
                Text("Patch Sharing & Application").font(.system(size: 14, weight: .semibold))
                Spacer()
                Picker("", selection: $tab) {
                    Text("Create & Share").tag("create")
                    Text("Apply Patch").tag("apply")
                }.pickerStyle(.segmented).frame(width: 240)
                Button("Close") { state.patchSheetOpen = false }
            }
            if tab == "create" {
                HStack {
                    Picker("Source", selection: $source) {
                        Text("All WIP").tag("all")
                        Text("Staged").tag("staged")
                        Text("Unstaged").tag("unstaged")
                    }.pickerStyle(.segmented)
                    Button("Copy") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(patchText, forType: .string)
                        state.toast("info", "Patch copied")
                    }
                }
                TextEditor(text: .constant(patchText)).font(.system(size: 11.5, design: .monospaced))
                    .task(id: source) {
                        guard let repo = state.activeRepoPath else { return }
                        patchText = (try? await GitService.createPatch(repoPath: repo, source: source).content) ?? ""
                    }
            } else {
                TextEditor(text: $applyText).font(.system(size: 11.5, design: .monospaced))
                HStack {
                    Toggle("3-way merge fallback (--3way)", isOn: $threeWay)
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
                    }.buttonStyle(.borderedProminent).tint(state.theme.accentGreen)
                }
            }
        }
        .padding(16).frame(minWidth: 520, idealWidth: 680, maxWidth: 880, minHeight: 400, idealHeight: 500, maxHeight: 720)
        .onAppear { tab = state.patchInitialMode }
    }
}

public struct CommandPaletteSheet: View {
    @Environment(AppState.self) private var state
    @State private var query = ""

    public init() {}

    public var body: some View {
        VStack(spacing: 10) {
            TextField("Type a command, branch, or repository...", text: $query).textFieldStyle(.roundedBorder)
            List {
                if state.activeRepoPath != nil {
                    Button("Git: Fetch All Remotes") {
                        state.commandPaletteOpen = false
                        Task { _ = try? await GitService.fetchAll(repoPath: state.activeRepoPath!, profile: state.activeProfile); await state.refreshCore() }
                    }
                }
                Button("Workspace: Open Folder & Discover Git Repos") {
                    state.commandPaletteOpen = false
                    state.openWorkspaceOpen = true
                }
                Button("Navigation: Launchpad") { state.commandPaletteOpen = false; state.mainView = .launchpad }
                Button("Navigation: Workspaces") { state.commandPaletteOpen = false; state.mainView = .workspaces }
                Button("View: Toggle Terminal Drawer") { state.commandPaletteOpen = false; state.terminalOpen.toggle() }
                Button("Preferences & Profiles") { state.commandPaletteOpen = false; state.settingsOpen = true }
                ForEach(state.branches.filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) }.prefix(25)) { b in
                    Button("Checkout Branch: \(b.name)") {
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
        .padding(14).frame(minWidth: 420, idealWidth: 520, maxWidth: 680, minHeight: 300, idealHeight: 380, maxHeight: 560)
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
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.system(size: 14, weight: .semibold))
            switch sheet {
            case .branch:
                TextField("Branch name (e.g. feature/auth)", text: $primary).textFieldStyle(.roundedBorder)
                Toggle("Checkout branch immediately", isOn: $checked)
            case .tag:
                TextField("Tag name (e.g. v1.0.0)", text: $primary).textFieldStyle(.roundedBorder)
                TextField("Annotation message (optional)", text: $message).textFieldStyle(.roundedBorder)
            case .stash:
                TextField("Stash message (optional)", text: $message).textFieldStyle(.roundedBorder)
                Toggle("Include untracked files (-u)", isOn: $checked)
            case .remote:
                TextField("Remote name (e.g. upstream)", text: $primary).textFieldStyle(.roundedBorder)
                TextField("Remote URL", text: $secondary).textFieldStyle(.roundedBorder)
            case .worktree:
                HStack {
                    TextField("Worktree directory path", text: $secondary).textFieldStyle(.roundedBorder)
                    Button("Browse") { if let d = AppState.pickDirectory() { secondary = d } }
                }
                TextField("Branch name", text: $primary).textFieldStyle(.roundedBorder)
                Toggle("Create new branch (-b)", isOn: $checked)
            case .submodule:
                TextField("Submodule Git URL", text: $secondary).textFieldStyle(.roundedBorder)
                TextField("Relative path", text: $primary).textFieldStyle(.roundedBorder)
            case .gitflowInit:
                Text("Initialize GitFlow with main/develop branches & feature/release/hotfix prefixes.")
                    .font(.system(size: 12)).foregroundStyle(.secondary)
            case .gitflowStart:
                Picker("Kind", selection: $gfKind) {
                    Text("Feature").tag("feature"); Text("Release").tag("release"); Text("Hotfix").tag("hotfix")
                }.pickerStyle(.segmented)
                TextField("Branch name", text: $primary).textFieldStyle(.roundedBorder)
            }
            HStack {
                Spacer()
                Button("Cancel") { state.actionSheet = nil }
                    .keyboardShortcut(.cancelAction)
                Button("Confirm") { submit() }
                    .buttonStyle(.borderedProminent)
                    .tint(state.theme.accentTeal)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(18).frame(minWidth: 360, idealWidth: 420, maxWidth: 520)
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

import SwiftUI

public struct MainWindowView: View {
    @Environment(AppState.self) private var state

    public init() {}

    public var body: some View {
        @Bindable var bindableState = state
        let t = state.theme

        ZStack(alignment: .bottomTrailing) {
            VStack(spacing: 0) {
                TopTabBarView()

                if state.mainView == .repo {
                    MainToolbarView()
                }

                VStack(spacing: 0) {
                    Group {
                        switch state.mainView {
                        case .newTab:
                            NewTabView()
                        case .launchpad:
                            LaunchpadView()
                        case .workspaces:
                            WorkspacesView()
                        case .repo:
                            if state.activeRepoPath != nil {
                                HSplitView {
                                    LeftSidebarView()
                                        .frame(minWidth: 180, idealWidth: 240, maxWidth: 380)

                                    Group {
                                        switch state.centerMode {
                                        case .graph:
                                            CommitGraphView()
                                        case .diff, .blame, .history:
                                            DiffViewerView()
                                        case .conflict:
                                            MergeConflictEditorView()
                                        case .rebase:
                                            InteractiveRebaseView()
                                        }
                                    }
                                    .frame(minWidth: 420, maxWidth: .infinity)

                                    RightInspectorView()
                                        .frame(minWidth: 260, idealWidth: 340, maxWidth: 480)
                                }
                            } else {
                                NewTabView()
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    if state.terminalOpen {
                        TerminalDrawerView()
                            .frame(height: 220)
                    }
                }
            }
            .background(t.bgApp)
            .foregroundStyle(t.textPrimary)

            // Toast Notifications
            VStack(alignment: .trailing, spacing: 6) {
                ForEach(state.toasts) { notice in
                    let borderCol: Color = notice.kind == "error" ? t.accentRed : (notice.kind == "success" ? t.accentGreen : t.accentTeal)
                    Text(notice.text)
                        .font(.system(size: 12, weight: .medium))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(t.bgModal)
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(borderCol, lineWidth: 1))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .shadow(color: .black.opacity(0.45), radius: 10, y: 4)
                        .onTapGesture { state.toasts.removeAll { $0.id == notice.id } }
                }
            }
            .padding(14)
        }
        .sheet(isPresented: $bindableState.settingsOpen) { SettingsSheet().environment(state) }
        .sheet(isPresented: $bindableState.openWorkspaceOpen) { OpenWorkspaceSheet().environment(state) }
        .sheet(isPresented: $bindableState.patchSheetOpen) { PatchSheet().environment(state) }
        .sheet(isPresented: $bindableState.commandPaletteOpen) { CommandPaletteSheet().environment(state) }
        .sheet(item: $bindableState.actionSheet) { sheet in
            ActionDialogSheet(sheet: sheet).environment(state)
        }
    }
}

struct TopTabBarView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        let t = state.theme
        HStack(spacing: 6) {
            Button {
                state.mainView = .newTab
            } label: {
                HStack(spacing: 6) {
                    OpenKrakenLogoView(size: 22)
                    Text("OpenKraken")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(t.textPrimary)
                }
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 6)

            tabModeButton(title: "Launchpad", icon: "paperplane.fill", view: .launchpad)
            tabModeButton(title: "Workspaces", icon: "square.stack.3d.up.fill", view: .workspaces)

            Divider().frame(height: 16).overlay(t.borderDefault)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(state.config.openTabs, id: \.self) { path in
                        let isActive = state.mainView == .repo && state.activeRepoPath == path
                        let name = URL(fileURLWithPath: path).lastPathComponent
                        HStack(spacing: 6) {
                            Image(systemName: "folder.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(isActive ? t.accentTeal : t.textMuted)
                            Text(name)
                                .font(.system(size: 12, weight: isActive ? .semibold : .regular))
                                .lineLimit(1)
                            if isActive, let br = state.status?.headBranch {
                                Text(br)
                                    .font(.system(size: 10))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(t.bgElevated)
                                    .clipShape(RoundedRectangle(cornerRadius: 4))
                            }
                            if isActive, (state.status?.dirtyCount ?? 0) > 0 {
                                Circle().fill(t.accentAmber).frame(width: 6, height: 6)
                            }
                            Button {
                                state.closeRepoTab(path)
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(t.textMuted)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(isActive ? t.bgToolbar : .clear)
                        .overlay(alignment: .top) {
                            if isActive { Rectangle().fill(t.accentTeal).frame(height: 2) }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                        .onTapGesture { state.selectRepoTab(path) }
                    }

                    Button {
                        state.mainView = .newTab
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(state.mainView == .newTab ? t.accentTeal : t.textSecondary)
                            .frame(width: 26, height: 26)
                    }
                    .buttonStyle(.plain)
                }
            }

            Spacer()

            Menu {
                ForEach(state.config.profiles) { prof in
                    Button {
                        var next = state.config
                        next.activeProfileId = prof.id
                        next.theme = prof.defaultTheme
                        state.saveConfig(next)
                        state.toast("info", "Switched to profile \"\(prof.name)\"")
                    } label: {
                        Label(prof.name, systemImage: prof.id == state.activeProfile?.id ? "checkmark" : "person")
                    }
                }
                Divider()
                Button("Manage Profiles...") {
                    state.settingsTab = "profiles"
                    state.settingsOpen = true
                }
            } label: {
                HStack(spacing: 6) {
                    ProfileAvatarView(profile: state.activeProfile, size: 18)
                    Text(state.activeProfile?.name ?? "Profile")
                        .font(.system(size: 11.5, weight: .medium))
                        .lineLimit(1)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(t.bgElevated)
                .overlay(RoundedRectangle(cornerRadius: 5).stroke(t.borderSubtle, lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 5))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()

            Button {
                state.settingsOpen = true
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 13))
                    .foregroundStyle(t.textSecondary)
                    .frame(width: 26, height: 26)
            }
            .buttonStyle(.plain)
        }
        .frame(height: 36)
        .padding(.horizontal, 8)
        .background(t.bgChrome)
        .overlay(alignment: .bottom) { Rectangle().fill(t.borderSubtle).frame(height: 1) }
    }

    @ViewBuilder
    private func tabModeButton(title: String, icon: String, view: MainTabView) -> some View {
        let t = state.theme
        let active = state.mainView == view
        Button {
            state.mainView = view
        } label: {
            HStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 11))
                Text(title).font(.system(size: 11.5, weight: .medium))
            }
            .foregroundStyle(active ? t.accentTeal : t.textSecondary)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(active ? t.bgElevated : .clear)
            .clipShape(RoundedRectangle(cornerRadius: 5))
        }
        .buttonStyle(.plain)
    }
}

struct MainToolbarView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        @Bindable var bindableState = state
        let t = state.theme

        HStack(spacing: 8) {
            // Undo / Redo
            HStack(spacing: 1) {
                Button {
                    Task {
                        guard let repo = state.activeRepoPath else { return }
                        do {
                            let msg = try await state.undoStore.undo(repoPath: repo)
                            await state.refreshCore()
                            state.toast("success", msg)
                        } catch { state.toast("error", error.localizedDescription) }
                    }
                } label: {
                    Image(systemName: "arrow.uturn.backward").frame(width: 26, height: 26)
                }
                .disabled(!state.undoState.canUndo)
                .help(state.undoState.undoLabel.map { "Undo: \($0)" } ?? "Undo")

                Button {
                    Task {
                        guard let repo = state.activeRepoPath else { return }
                        do {
                            let msg = try await state.undoStore.redo(repoPath: repo)
                            await state.refreshCore()
                            state.toast("success", msg)
                        } catch { state.toast("error", error.localizedDescription) }
                    }
                } label: {
                    Image(systemName: "arrow.uturn.forward").frame(width: 26, height: 26)
                }
                .disabled(!state.undoState.canRedo)
                .help(state.undoState.redoLabel.map { "Redo: \($0)" } ?? "Redo")
            }
            .buttonStyle(.plain)
            .background(t.bgElevated)
            .overlay(RoundedRectangle(cornerRadius: 5).stroke(t.borderDefault, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 5))

            toolbarBtn(title: "Fetch", icon: "arrow.triangle.2.circlepath") {
                Task {
                    guard let repo = state.activeRepoPath else { return }
                    do {
                        _ = try await GitService.fetchAll(repoPath: repo, profile: state.activeProfile)
                        await state.refreshCore()
                        state.toast("success", "Fetched all remotes")
                    } catch { state.toast("error", error.localizedDescription) }
                }
            }

            Menu {
                Button("Pull (Default)") { runPull("default") }
                Button("Pull (Fast-Forward Only)") { runPull("ff-only") }
                Button("Pull (Rebase)") { runPull("rebase") }
            } label: {
                Label("Pull", systemImage: "arrow.down.to.line")
                    .font(.system(size: 12, weight: .medium))
                    .padding(.horizontal, 9).padding(.vertical, 5)
                    .background(t.bgElevated)
                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(t.borderDefault, lineWidth: 1))
                    .clipShape(RoundedRectangle(cornerRadius: 5))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()

            Menu {
                Button("Push") { runPush(force: false, tags: false) }
                Button("Push with Tags") { runPush(force: false, tags: true) }
                Button("Force Push (--force-with-lease)") { runPush(force: true, tags: false) }
            } label: {
                Label("Push", systemImage: "arrow.up.to.line")
                    .font(.system(size: 12, weight: .medium))
                    .padding(.horizontal, 9).padding(.vertical, 5)
                    .background(t.bgElevated)
                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(t.borderDefault, lineWidth: 1))
                    .clipShape(RoundedRectangle(cornerRadius: 5))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()

            Spacer()

            toolbarBtn(title: "Branch", icon: "arrow.branch") {
                state.actionSheet = .branch(startPoint: nil)
            }
            toolbarBtn(title: "Stash", icon: "archivebox") {
                state.actionSheet = .stash
            }
            toolbarBtn(title: "Pop", icon: "tray.and.arrow.up") {
                Task {
                    guard let repo = state.activeRepoPath else { return }
                    do {
                        _ = try await GitService.popStash(repoPath: repo, index: 0)
                        await state.refreshCore()
                        state.toast("success", "Popped stash@{0}")
                    } catch { state.toast("error", error.localizedDescription) }
                }
            }
            toolbarBtn(title: "GitFlow", icon: "point.topleft.down.curvedto.point.bottomright.up") {
                state.actionSheet = (state.gitflow?.initialized == true) ? .gitflowStart : .gitflowInit
            }
            toolbarBtn(title: "Patch", icon: "doc.badge.plus") {
                state.patchInitialMode = "create"
                state.patchSheetOpen = true
            }
            toolbarBtn(title: "Terminal", icon: "terminal", active: state.terminalOpen) {
                state.terminalOpen.toggle()
            }

            Spacer()

            HStack(spacing: 5) {
                Image(systemName: "magnifyingglass").font(.system(size: 11)).foregroundStyle(t.textMuted)
                TextField("Search commits...", text: $bindableState.searchQuery)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .frame(width: 150)
                    .onSubmit { Task { await state.refreshCore() } }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(t.bgInput)
            .overlay(RoundedRectangle(cornerRadius: 5).stroke(t.borderDefault, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 5))

            toolbarBtn(title: "⌘P", icon: "command") {
                state.commandPaletteOpen = true
            }

            Menu {
                ForEach(ThemeName.allCases, id: \.self) { th in
                    Button {
                        state.setTheme(th)
                    } label: {
                        Label(th.displayName, systemImage: state.config.theme == th ? "checkmark" : "paintpalette")
                    }
                }
            } label: {
                Image(systemName: "paintpalette")
                    .font(.system(size: 12))
                    .frame(width: 28, height: 26)
                    .background(t.bgElevated)
                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(t.borderDefault, lineWidth: 1))
                    .clipShape(RoundedRectangle(cornerRadius: 5))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
        }
        .frame(height: 42)
        .padding(.horizontal, 10)
        .background(t.bgToolbar)
        .overlay(alignment: .bottom) { Rectangle().fill(t.borderSubtle).frame(height: 1) }
    }

    private func runPull(_ mode: String) {
        Task {
            await state.runRecordedMutatingAction(label: "Pull (\(mode))") {
                try await GitService.pullRepo(repoPath: state.activeRepoPath!, mode: mode, profile: state.activeProfile)
            }
        }
    }

    private func runPush(force: Bool, tags: Bool) {
        Task {
            guard let repo = state.activeRepoPath else { return }
            do {
                _ = try await GitService.pushRepo(repoPath: repo, forceWithLease: force, includeTags: tags, profile: state.activeProfile)
                await state.refreshCore()
                state.toast("success", "Push completed")
            } catch { state.toast("error", error.localizedDescription) }
        }
    }

    @ViewBuilder
    private func toolbarBtn(title: String, icon: String, active: Bool = false, action: @escaping () -> Void) -> some View {
        let t = state.theme
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 11.5))
                Text(title).font(.system(size: 11.5, weight: .medium))
            }
            .foregroundStyle(active ? t.accentTeal : t.textPrimary)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(active ? t.accentTeal.opacity(0.16) : t.bgElevated)
            .overlay(RoundedRectangle(cornerRadius: 5).stroke(active ? t.accentTeal : t.borderDefault, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 5))
        }
        .buttonStyle(.plain)
    }
}

import SwiftUI

public struct MainWindowView: View {
    @Environment(AppState.self) private var state
    @State private var termDragStartHeight: CGFloat?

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

                GeometryReader { geo in
                    let totalW = max(600, geo.size.width)
                    let totalH = max(360, geo.size.height)
                    let leftMax = min(360, max(200, totalW * 0.30))
                    let rightMax = min(460, max(260, totalW * 0.36))
                    let centerMin = min(360, max(240, totalW * 0.36))
                    let clampedTermH = min(max(110, state.terminalHeight), max(140, totalH * 0.52))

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
                                        if state.leftSidebarVisible {
                                            LeftSidebarView()
                                                .frame(minWidth: 165, idealWidth: 235, maxWidth: leftMax)
                                        }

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
                                        .frame(minWidth: centerMin, maxWidth: .infinity)

                                        if state.rightInspectorVisible {
                                            RightInspectorView()
                                                .frame(minWidth: 240, idealWidth: 330, maxWidth: rightMax)
                                        }
                                    }
                                } else {
                                    NewTabView()
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                        if state.terminalOpen {
                            Rectangle()
                                .fill(t.borderDefault)
                                .frame(height: 5)
                                .contentShape(Rectangle())
                                .gesture(
                                    DragGesture(minimumDistance: 1)
                                        .onChanged { value in
                                            if termDragStartHeight == nil {
                                                termDragStartHeight = clampedTermH
                                            }
                                            let base = termDragStartHeight ?? clampedTermH
                                            let next = base - value.translation.height
                                            state.terminalHeight = min(max(110, next), max(140, totalH * 0.52))
                                        }
                                        .onEnded { _ in
                                            termDragStartHeight = nil
                                        }
                                )
                                .help("Drag to resize terminal height")

                            TerminalDrawerView()
                                .frame(height: clampedTermH)
                        }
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
        GeometryReader { geo in
            let w = geo.size.width
            let showBrandText = w >= 960
            let showNavText = w >= 860
            let showProfileText = w >= 820

            HStack(spacing: 6) {
                Button {
                    state.mainView = .newTab
                } label: {
                    HStack(spacing: 6) {
                        OpenKrakenLogoView(size: 22)
                        if showBrandText {
                            Text("OpenKraken")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(t.textPrimary)
                        }
                    }
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 6)
                .help("OpenKraken Home / New Tab (⌘T)")

                tabModeButton(title: "Launchpad", icon: "paperplane.fill", view: .launchpad, showLabel: showNavText)
                    .help("Launchpad — Pull Requests, Issues & WIP")
                tabModeButton(title: "Workspaces", icon: "square.stack.3d.up.fill", view: .workspaces, showLabel: showNavText)
                    .help("Workspaces — Multi-repository groups")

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
                                    .truncationMode(.tail)
                                    .frame(maxWidth: 150, alignment: .leading)
                                if isActive, let br = state.status?.headBranch {
                                    Text(br)
                                        .font(.system(size: 10))
                                        .lineLimit(1)
                                        .truncationMode(.tail)
                                        .frame(maxWidth: 80)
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
                            .help(path)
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
                        .help("Open / Clone / Init Repository (⌘T)")
                    }
                }
                .frame(maxWidth: .infinity)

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
                        if showProfileText {
                            Text(state.activeProfile?.name ?? "Profile")
                                .font(.system(size: 11.5, weight: .medium))
                                .lineLimit(1)
                                .frame(maxWidth: 90)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(t.bgElevated)
                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(t.borderSubtle, lineWidth: 1))
                    .clipShape(RoundedRectangle(cornerRadius: 5))
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .help("Switch Git Profile")

                Button {
                    state.settingsOpen = true
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 13))
                        .foregroundStyle(t.textSecondary)
                        .frame(width: 26, height: 26)
                }
                .buttonStyle(.plain)
                .help("Preferences & Integrations (⌘,)")
            }
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(height: 36)
        .background(t.bgChrome)
        .overlay(alignment: .bottom) { Rectangle().fill(t.borderSubtle).frame(height: 1) }
    }

    @ViewBuilder
    private func tabModeButton(title: String, icon: String, view: MainTabView, showLabel: Bool) -> some View {
        let t = state.theme
        let active = state.mainView == view
        Button {
            state.mainView = view
        } label: {
            HStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 11))
                if showLabel {
                    Text(title).font(.system(size: 11.5, weight: .medium))
                }
            }
            .foregroundStyle(active ? t.accentTeal : t.textSecondary)
            .padding(.horizontal, showLabel ? 9 : 7)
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

        GeometryReader { geo in
            let w = geo.size.width
            let showPrimaryLabels = w >= 960
            let showSecondaryLabels = w >= 1180
            let searchWidth: CGFloat = w < 860 ? 105 : (w < 1100 ? 135 : 165)

            HStack(spacing: 6) {
                toolbarBtn(title: "", icon: "sidebar.left", active: state.leftSidebarVisible) {
                    state.leftSidebarVisible.toggle()
                }
                .help("Toggle Left Sidebar (⌘B)")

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

                toolbarBtn(title: showPrimaryLabels ? "Fetch" : "", icon: "arrow.triangle.2.circlepath") {
                    Task {
                        guard let repo = state.activeRepoPath else { return }
                        do {
                            _ = try await GitService.fetchAll(repoPath: repo, profile: state.activeProfile)
                            await state.refreshCore()
                            state.toast("success", "Fetched all remotes")
                        } catch { state.toast("error", error.localizedDescription) }
                    }
                }
                .help("Fetch all remotes")

                Menu {
                    Button("Pull (Default)") { runPull("default") }
                    Button("Pull (Fast-Forward Only)") { runPull("ff-only") }
                    Button("Pull (Rebase)") { runPull("rebase") }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.down.to.line").font(.system(size: 11.5))
                        if showPrimaryLabels { Text("Pull").font(.system(size: 12, weight: .medium)) }
                    }
                    .padding(.horizontal, 8).padding(.vertical, 5)
                    .background(t.bgElevated)
                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(t.borderDefault, lineWidth: 1))
                    .clipShape(RoundedRectangle(cornerRadius: 5))
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .help("Pull from remote")

                Menu {
                    Button("Push") { runPush(force: false, tags: false) }
                    Button("Push with Tags") { runPush(force: false, tags: true) }
                    Button("Force Push (--force-with-lease)") { runPush(force: true, tags: false) }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.up.to.line").font(.system(size: 11.5))
                        if showPrimaryLabels { Text("Push").font(.system(size: 12, weight: .medium)) }
                    }
                    .padding(.horizontal, 8).padding(.vertical, 5)
                    .background(t.bgElevated)
                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(t.borderDefault, lineWidth: 1))
                    .clipShape(RoundedRectangle(cornerRadius: 5))
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .help("Push to remote")

                Spacer(minLength: 4)

                toolbarBtn(title: showPrimaryLabels ? "Branch" : "", icon: "arrow.branch") {
                    state.actionSheet = .branch(startPoint: nil)
                }
                .help("Create Branch")

                toolbarBtn(title: showPrimaryLabels ? "Stash" : "", icon: "archivebox") {
                    state.actionSheet = .stash
                }
                .help("Stash changes")

                toolbarBtn(title: showPrimaryLabels ? "Pop" : "", icon: "tray.and.arrow.up") {
                    Task {
                        guard let repo = state.activeRepoPath else { return }
                        do {
                            _ = try await GitService.popStash(repoPath: repo, index: 0)
                            await state.refreshCore()
                            state.toast("success", "Popped stash@{0}")
                        } catch { state.toast("error", error.localizedDescription) }
                    }
                }
                .help("Pop latest stash")

                toolbarBtn(title: showSecondaryLabels ? "GitFlow" : "", icon: "point.topleft.down.curvedto.point.bottomright.up") {
                    state.actionSheet = (state.gitflow?.initialized == true) ? .gitflowStart : .gitflowInit
                }
                .help("GitFlow Workflow")

                toolbarBtn(title: showSecondaryLabels ? "Patch" : "", icon: "doc.badge.plus") {
                    state.patchInitialMode = "create"
                    state.patchSheetOpen = true
                }
                .help("Create / Apply Git Patch")

                toolbarBtn(title: showSecondaryLabels ? "Terminal" : "", icon: "terminal", active: state.terminalOpen) {
                    state.terminalOpen.toggle()
                }
                .help("Toggle Built-in Terminal (⌘`)")

                Spacer(minLength: 4)

                HStack(spacing: 4) {
                    Image(systemName: "magnifyingglass").font(.system(size: 11)).foregroundStyle(t.textMuted)
                    TextField("Search commits...", text: $bindableState.searchQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .frame(width: searchWidth)
                        .onSubmit { Task { await state.refreshCore() } }
                    if !state.searchQuery.isEmpty {
                        Button {
                            state.searchQuery = ""
                            Task { await state.refreshCore() }
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(t.textMuted)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(t.bgInput)
                .overlay(RoundedRectangle(cornerRadius: 5).stroke(t.borderDefault, lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 5))

                toolbarBtn(title: showSecondaryLabels ? "⌘P" : "", icon: "command") {
                    state.commandPaletteOpen = true
                }
                .help("Command Palette (⌘P)")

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
                .help("Switch Theme")

                toolbarBtn(title: "", icon: "sidebar.right", active: state.rightInspectorVisible) {
                    state.rightInspectorVisible.toggle()
                }
                .help("Toggle Right Inspector (⌘⌥I)")
            }
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(height: 42)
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
                if !title.isEmpty {
                    Text(title).font(.system(size: 11.5, weight: .medium))
                }
            }
            .foregroundStyle(active ? t.accentTeal : t.textPrimary)
            .padding(.horizontal, title.isEmpty ? 7 : 8)
            .padding(.vertical, 5)
            .background(active ? t.accentTeal.opacity(0.16) : t.bgElevated)
            .overlay(RoundedRectangle(cornerRadius: 5).stroke(active ? t.accentTeal : t.borderDefault, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 5))
        }
        .buttonStyle(.plain)
    }
}

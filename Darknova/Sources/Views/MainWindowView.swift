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
                            // 5pt drag target drawn as a 1px hairline.
                            Rectangle()
                                .fill(t.bg)
                                .frame(height: 5)
                                .overlay {
                                    Rectangle().fill(t.lineStrong).frame(height: 1)
                                }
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
            .background(t.bg)
            .foregroundStyle(t.fg)

            // Toast notifications
            VStack(alignment: .trailing, spacing: 6) {
                ForEach(state.toasts) { notice in
                    let accent: Color = notice.kind == "error" ? t.danger : (notice.kind == "success" ? t.success : t.lineStrong)
                    HStack(spacing: 8) {
                        AppStatusDot(color: notice.kind == "info" ? t.fg : accent)
                        Text(notice.text)
                            .font(AppFont.body(12, weight: .medium))
                            .foregroundStyle(t.fg)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(t.panel)
                    .overlay {
                        Rectangle().strokeBorder(accent, lineWidth: 1)
                    }
                    .onTapGesture { state.toasts.removeAll { $0.id == notice.id } }
                    .transition(.opacity)
                }
            }
            .padding(14)
            .animation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.18), value: state.toasts)
        }
        .appChrome(t)
        .sheet(isPresented: $bindableState.settingsOpen) { SettingsSheet().environment(state).appChrome(t) }
        .sheet(isPresented: $bindableState.openWorkspaceOpen) { OpenWorkspaceSheet().environment(state).appChrome(t) }
        .sheet(isPresented: $bindableState.patchSheetOpen) { PatchSheet().environment(state).appChrome(t) }
        .sheet(isPresented: $bindableState.commandPaletteOpen) { CommandPaletteSheet().environment(state).appChrome(t) }
        .sheet(item: $bindableState.actionSheet) { sheet in
            ActionDialogSheet(sheet: sheet).environment(state).appChrome(t)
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

            HStack(spacing: 4) {
                Button {
                    state.mainView = .newTab
                } label: {
                    HStack(spacing: 8) {
                        AppLogoView(size: 16)
                        if showBrandText {
                            Text("DARKNOVA")
                                .font(.system(size: 12, weight: .bold))
                                .tracking(1.6)
                                .foregroundStyle(t.fg)
                        }
                    }
                    .padding(.horizontal, 6)
                    .frame(height: 36)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Darknova Home / New Tab (⌘T)")

                tabModeButton(title: "Launchpad", icon: "paperplane", view: .launchpad, showLabel: showNavText)
                    .help("Launchpad — Pull Requests, Issues & WIP")
                tabModeButton(title: "Workspaces", icon: "square.stack.3d.up", view: .workspaces, showLabel: showNavText)
                    .help("Workspaces — Multi-repository groups")

                AppHairline(vertical: true)
                    .frame(height: 16)
                    .padding(.horizontal, 4)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 0) {
                        ForEach(state.config.openTabs, id: \.self) { path in
                            let isActive = state.mainView == .repo && state.activeRepoPath == path
                            let name = URL(fileURLWithPath: path).lastPathComponent
                            HStack(spacing: 6) {
                                Text(name)
                                    .font(AppFont.body(12, weight: isActive ? .semibold : .regular))
                                    .foregroundStyle(isActive ? t.fg : t.muted)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                    .frame(maxWidth: 150, alignment: .leading)
                                if isActive, let br = state.status?.headBranch {
                                    Text(br)
                                        .font(AppFont.mono(10.5))
                                        .foregroundStyle(t.soft)
                                        .lineLimit(1)
                                        .truncationMode(.tail)
                                        .frame(maxWidth: 90)
                                }
                                if isActive, (state.status?.dirtyCount ?? 0) > 0 {
                                    AppStatusDot(color: t.warning)
                                }
                                Button {
                                    state.closeRepoTab(path)
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 8.5, weight: .semibold))
                                }
                                .buttonStyle(AppIconButtonStyle(size: 16))
                                .help("Close tab")
                            }
                            .padding(.leading, 12)
                            .padding(.trailing, 6)
                            .frame(height: 36)
                            .background(isActive ? t.bg : Color.clear)
                            .overlay(alignment: .top) {
                                if isActive { Rectangle().fill(t.fg).frame(height: 2) }
                            }
                            .overlay(alignment: .trailing) {
                                Rectangle().fill(t.line).frame(width: 1)
                            }
                            .contentShape(Rectangle())
                            .onTapGesture { state.selectRepoTab(path) }
                            .help(path)
                        }

                        Button {
                            state.mainView = .newTab
                        } label: {
                            Image(systemName: "plus")
                        }
                        .buttonStyle(AppIconButtonStyle(active: state.mainView == .newTab))
                        .padding(.leading, 4)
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
                        ProfileAvatarView(profile: state.activeProfile, size: 16)
                        if showProfileText {
                            Text(state.activeProfile?.name ?? "Profile")
                                .font(AppFont.body(11.5, weight: .medium))
                                .lineLimit(1)
                        }
                    }
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .appMenuFrame(height: 24)
                .help("Switch Git Profile")

                Button {
                    state.settingsOpen = true
                } label: {
                    Image(systemName: "gearshape")
                }
                .buttonStyle(AppIconButtonStyle())
                .help("Preferences & Integrations (⌘,)")
            }
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(height: 36)
        .background(t.panel)
        .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }
    }

    @ViewBuilder
    private func tabModeButton(title: String, icon: String, view: MainTabView, showLabel: Bool) -> some View {
        let t = state.theme
        let active = state.mainView == view
        Button {
            state.mainView = view
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 11, weight: .regular))
                if showLabel {
                    Text(title)
                        .font(AppFont.label)
                        .textCase(.uppercase)
                        .tracking(AppFont.labelTracking)
                }
            }
            .foregroundStyle(active ? t.fg : t.muted)
            .padding(.horizontal, showLabel ? 8 : 6)
            .frame(height: 36)
            .overlay(alignment: .bottom) {
                if active { Rectangle().fill(t.fg).frame(height: 2) }
            }
            .contentShape(Rectangle())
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

            HStack(spacing: 2) {
                toolbarBtn(title: "", icon: "sidebar.left", active: state.leftSidebarVisible) {
                    state.leftSidebarVisible.toggle()
                }
                .help("Toggle Left Sidebar (⌘B)")

                // Undo / Redo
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
                    Image(systemName: "arrow.uturn.backward")
                }
                .buttonStyle(AppIconButtonStyle(size: 28))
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
                    Image(systemName: "arrow.uturn.forward")
                }
                .buttonStyle(AppIconButtonStyle(size: 28))
                .disabled(!state.undoState.canRedo)
                .help(state.undoState.redoLabel.map { "Redo: \($0)" } ?? "Redo")

                toolbarDivider()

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
                    toolbarMenuLabel(title: showPrimaryLabels ? "PULL" : "", icon: "arrow.down.to.line")
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .padding(.horizontal, 6)
                .frame(height: 28)
                .help("Pull from remote")

                Menu {
                    Button("Push") { runPush(force: false, tags: false) }
                    Button("Push with Tags") { runPush(force: false, tags: true) }
                    Button("Force Push (--force-with-lease)") { runPush(force: true, tags: false) }
                } label: {
                    toolbarMenuLabel(title: showPrimaryLabels ? "PUSH" : "", icon: "arrow.up.to.line")
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .padding(.horizontal, 6)
                .frame(height: 28)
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

                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").font(.system(size: 11)).foregroundStyle(t.muted)
                    TextField("Search commits...", text: $bindableState.searchQuery)
                        .textFieldStyle(.plain)
                        .font(AppFont.body(12))
                        .frame(width: searchWidth)
                        .onSubmit { Task { await state.refreshCore() } }
                    if !state.searchQuery.isEmpty {
                        Button {
                            state.searchQuery = ""
                            Task { await state.refreshCore() }
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 9, weight: .semibold))
                        }
                        .buttonStyle(AppIconButtonStyle(size: 16))
                    }
                }
                .padding(.horizontal, 8)
                .frame(height: 26)
                .background(t.raised)
                .overlay {
                    Rectangle().strokeBorder(t.lineStrong, lineWidth: 1)
                }

                toolbarBtn(title: showSecondaryLabels ? "⌘P" : "", icon: "command") {
                    state.commandPaletteOpen = true
                }
                .help("Command Palette (⌘P)")

                Menu {
                    ForEach(ThemeName.allCases, id: \.self) { th in
                        Button {
                            state.setTheme(th)
                        } label: {
                            if state.config.theme == th {
                                Label(th.displayName, systemImage: "checkmark")
                            } else {
                                Text(th.displayName)
                            }
                        }
                    }
                } label: {
                    Image(systemName: "circle.lefthalf.filled")
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .frame(width: 28, height: 28)
                .help("Theme: System, Dark or Light")

                toolbarBtn(title: "", icon: "sidebar.right", active: state.rightInspectorVisible) {
                    state.rightInspectorVisible.toggle()
                }
                .help("Toggle Right Inspector (⌘⌥I)")
            }
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(height: 40)
        .background(t.panel)
        .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }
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

    private func toolbarDivider() -> some View {
        AppHairline(vertical: true)
            .frame(height: 16)
            .padding(.horizontal, 4)
    }

    @ViewBuilder
    private func toolbarMenuLabel(title: String, icon: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
            if !title.isEmpty {
                Text(title)
            }
        }
    }

    @ViewBuilder
    private func toolbarBtn(title: String, icon: String, active: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 11.5, weight: .regular))
                if !title.isEmpty {
                    Text(title)
                        .font(AppFont.label)
                        .textCase(.uppercase)
                        .tracking(1.2)
                        .lineLimit(1)
                }
            }
        }
        .buttonStyle(AppToolbarButtonStyle(active: active))
    }
}

import SwiftUI
import AppKit

public struct LeftSidebarView: View {
    @Environment(AppState.self) private var state
    @State private var expanded: Set<String> = ["local", "remote", "stashes"]
    @State private var lfsPattern = ""

    public init() {}

    public var body: some View {
        let t = state.theme
        let localBranches = state.branches.filter { !$0.isRemote }
        let remoteBranches = state.branches.filter { $0.isRemote }

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if !state.branchFilter.isEmpty {
                    HStack(spacing: 6) {
                        AppLabel("Filter")
                        Text(state.branchFilter)
                            .font(AppFont.mono(11))
                            .foregroundStyle(t.fg)
                            .lineLimit(1)
                            .truncationMode(.tail)
                        Spacer(minLength: 4)
                        Button("Clear") {
                            state.branchFilter = ""
                            Task { await state.refreshCore() }
                        }
                        .buttonStyle(AppButtonStyle(.text))
                        .fixedSize()
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 30)
                    .background(t.selection)
                    .overlay(alignment: .leading) { Rectangle().fill(t.fg).frame(width: 2) }
                    .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }
                }

                // LOCAL BRANCHES
                sectionHeader(id: "local", icon: "laptopcomputer", title: "Local", count: "\(localBranches.count)", first: true) {
                    state.actionSheet = .branch(startPoint: nil)
                }
                if expanded.contains("local") {
                    ForEach(localBranches) { br in
                        SidebarRow(selected: state.branchFilter == br.name) {
                            HStack(spacing: 7) {
                                if br.isHead {
                                    AppStatusDot(color: t.fg)
                                        .frame(width: 10)
                                } else {
                                    Image(systemName: "arrow.branch")
                                        .font(.system(size: 10, weight: .regular))
                                        .foregroundStyle(t.muted)
                                        .frame(width: 10)
                                }
                                Text(br.name)
                                    .font(AppFont.body(12, weight: br.isHead ? .semibold : .regular))
                                    .foregroundStyle(br.isHead ? t.fg : t.soft)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                Spacer(minLength: 4)
                                if br.ahead > 0 || br.behind > 0 {
                                    Text("\(br.ahead > 0 ? "↑\(br.ahead)" : "")\(br.behind > 0 ? "↓\(br.behind)" : "")")
                                        .font(AppFont.mono(10.5))
                                        .foregroundStyle(t.muted)
                                        .lineLimit(1)
                                        .fixedSize()
                                }
                            }
                        }
                        .onTapGesture(count: 2) { checkout(br.name) }
                        .onTapGesture(count: 1) {
                            state.branchFilter = (state.branchFilter == br.name) ? "" : br.name
                            Task { await state.refreshCore() }
                        }
                        .contextMenu {
                            Button("Checkout \(br.name)") { checkout(br.name) }
                            Button("Merge \(br.name) into HEAD") {
                                Task {
                                    await state.runRecordedMutatingAction(label: "Merge \(br.name)") {
                                        try await GitService.mergeBranch(repoPath: state.activeRepoPath!, source: br.name, profile: state.activeProfile)
                                    }
                                }
                            }
                            Button("Rebase HEAD onto \(br.name)") {
                                Task {
                                    await state.runRecordedMutatingAction(label: "Rebase onto \(br.name)") {
                                        try await GitService.rebaseBranch(repoPath: state.activeRepoPath!, onto: br.name, profile: state.activeProfile)
                                    }
                                }
                            }
                            Button("Interactive Rebase onto \(br.name)") {
                                Task { await state.openInteractiveRebase(br.name) }
                            }
                            if !br.isHead {
                                Divider()
                                Button("Delete Branch", role: .destructive) {
                                    Task {
                                        guard let repo = state.activeRepoPath else { return }
                                        do {
                                            _ = try await GitService.deleteBranch(repoPath: repo, name: br.name, force: false)
                                            await state.refreshCore()
                                            state.toast("success", "Deleted \(br.name)")
                                        } catch {
                                            state.toast("error", error.localizedDescription)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // REMOTES
                sectionHeader(id: "remote", icon: "cloud", title: "Remote", count: "\(remoteBranches.count)") {
                    state.actionSheet = .remote
                }
                if expanded.contains("remote") {
                    ForEach(remoteBranches) { rb in
                        SidebarRow {
                            HStack(spacing: 7) {
                                Image(systemName: "cloud")
                                    .font(.system(size: 10, weight: .regular))
                                    .foregroundStyle(t.muted)
                                    .frame(width: 10)
                                Text(rb.name)
                                    .font(AppFont.body(12))
                                    .foregroundStyle(t.soft)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                Spacer(minLength: 4)
                            }
                        }
                        .onTapGesture(count: 2) { checkout(rb.name) }
                    }
                }

                // PULL REQUESTS
                sectionHeader(id: "prs", icon: "arrow.triangle.pull", title: "Pull Requests", count: "\(state.pullRequests.count)")
                if expanded.contains("prs") {
                    ForEach(state.pullRequests) { pr in
                        SidebarRow {
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text("#\(pr.number)")
                                        .font(AppFont.mono(11))
                                        .foregroundStyle(t.muted)
                                        .fixedSize()
                                    Text(pr.title)
                                        .font(AppFont.body(11.5, weight: .medium))
                                        .foregroundStyle(t.fg)
                                        .lineLimit(1)
                                        .truncationMode(.tail)
                                }
                                HStack {
                                    Text(pr.sourceBranch)
                                        .font(AppFont.mono(10.5))
                                        .foregroundStyle(t.muted)
                                        .lineLimit(1)
                                        .truncationMode(.tail)
                                    Spacer(minLength: 4)
                                    Button("Checkout") {
                                        Task {
                                            guard let repo = state.activeRepoPath else { return }
                                            do {
                                                _ = try await ForgeService.checkoutPullRequest(repoPath: repo, prNumber: pr.number, sourceBranch: pr.sourceBranch)
                                                await state.refreshCore()
                                                state.toast("success", "Checked out PR #\(pr.number)")
                                            } catch { state.toast("error", error.localizedDescription) }
                                        }
                                    }
                                    .buttonStyle(AppButtonStyle(.text))
                                    .fixedSize()
                                }
                            }
                        }
                    }
                }

                // ISSUES
                sectionHeader(id: "issues", icon: "exclamationmark.circle", title: "Issues", count: "\(state.issues.count)")
                if expanded.contains("issues") {
                    ForEach(state.issues) { iss in
                        Button {
                            if let url = URL(string: iss.url) { NSWorkspace.shared.open(url) }
                        } label: {
                            HStack(spacing: 6) {
                                Text("#\(iss.number)")
                                    .font(AppFont.mono(11))
                                    .foregroundStyle(t.muted)
                                    .fixedSize()
                                Text(iss.title)
                                    .font(AppFont.body(11.5))
                                    .foregroundStyle(t.soft)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                Spacer(minLength: 4)
                                Image(systemName: "arrow.up.right")
                                    .font(.system(size: 9, weight: .regular))
                                    .foregroundStyle(t.muted)
                            }
                            .padding(.horizontal, 14).padding(.vertical, 4)
                        }
                        .buttonStyle(AppRowButtonStyle())
                    }
                }

                // WORKTREES
                sectionHeader(id: "worktrees", icon: "folder.badge.gearshape", title: "Worktrees", count: "\(state.worktrees.count)") {
                    state.actionSheet = .worktree
                }
                if expanded.contains("worktrees") {
                    ForEach(state.worktrees) { wt in
                        SidebarRow {
                            HStack(spacing: 7) {
                                Image(systemName: "arrow.branch")
                                    .font(.system(size: 10, weight: .regular))
                                    .foregroundStyle(wt.isMain ? t.fg : t.muted)
                                    .frame(width: 10)
                                Text(wt.branch ?? String(wt.headSha.prefix(7)))
                                    .font(AppFont.body(12))
                                    .foregroundStyle(wt.isMain ? t.fg : t.soft)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                Spacer(minLength: 4)
                                if !wt.isMain {
                                    Button {
                                        Task {
                                            guard let repo = state.activeRepoPath else { return }
                                            _ = try? await GitService.removeWorktree(repoPath: repo, path: wt.path)
                                            await state.refreshCore()
                                        }
                                    } label: {
                                        Image(systemName: "trash").font(.system(size: 10, weight: .regular))
                                    }
                                    .buttonStyle(AppIconButtonStyle(size: 18, tint: t.danger))
                                    .help("Remove worktree")
                                }
                            }
                        }
                        .onTapGesture { Task { await state.openRepoTab(wt.path) } }
                    }
                }

                // TAGS
                sectionHeader(id: "tags", icon: "tag", title: "Tags", count: "\(state.tags.count)") {
                    state.actionSheet = .tag(targetSha: nil)
                }
                if expanded.contains("tags") {
                    ForEach(state.tags) { tag in
                        SidebarRow {
                            HStack(spacing: 7) {
                                Image(systemName: "tag")
                                    .font(.system(size: 10, weight: .regular))
                                    .foregroundStyle(t.muted)
                                    .frame(width: 10)
                                Text(tag.name)
                                    .font(AppFont.mono(11.5))
                                    .foregroundStyle(t.soft)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                Spacer(minLength: 4)
                            }
                        }
                        .onTapGesture(count: 2) { checkout(tag.name) }
                    }
                }

                // STASHES
                sectionHeader(id: "stashes", icon: "archivebox", title: "Stashes", count: "\(state.stashes.count)") {
                    state.actionSheet = .stash
                }
                if expanded.contains("stashes") {
                    ForEach(state.stashes) { st in
                        SidebarRow {
                            HStack(spacing: 7) {
                                Image(systemName: "archivebox")
                                    .font(.system(size: 10, weight: .regular))
                                    .foregroundStyle(t.muted)
                                    .frame(width: 10)
                                Text(st.message)
                                    .font(AppFont.body(11.5))
                                    .foregroundStyle(t.soft)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                Spacer(minLength: 4)
                            }
                        }
                        .contextMenu {
                            Button("Apply \(st.name)") {
                                Task {
                                    guard let repo = state.activeRepoPath else { return }
                                    _ = try? await GitService.applyStash(repoPath: repo, index: st.index)
                                    await state.refreshCore()
                                }
                            }
                            Button("Pop \(st.name)") {
                                Task {
                                    guard let repo = state.activeRepoPath else { return }
                                    _ = try? await GitService.popStash(repoPath: repo, index: st.index)
                                    await state.refreshCore()
                                }
                            }
                            Button("Drop \(st.name)", role: .destructive) {
                                Task {
                                    guard let repo = state.activeRepoPath else { return }
                                    _ = try? await GitService.dropStash(repoPath: repo, index: st.index)
                                    await state.refreshCore()
                                }
                            }
                        }
                    }
                }

                // SUBMODULES
                sectionHeader(id: "submodules", icon: "shippingbox", title: "Submodules", count: "\(state.submodules.count)") {
                    state.actionSheet = .submodule
                }
                if expanded.contains("submodules") {
                    ForEach(state.submodules) { sm in
                        SidebarRow {
                            HStack {
                                Text(sm.path)
                                    .font(AppFont.mono(11))
                                    .foregroundStyle(t.soft)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                Spacer(minLength: 4)
                                Text(sm.status)
                                    .font(AppFont.mono(10))
                                    .foregroundStyle(t.muted)
                                    .lineLimit(1)
                                    .fixedSize()
                            }
                        }
                    }
                }

                // GITFLOW
                sectionHeader(id: "gitflow", icon: "point.topleft.down.curvedto.point.bottomright.up", title: "GitFlow", count: (state.gitflow?.initialized == true) ? "ON" : "OFF")
                if expanded.contains("gitflow") {
                    VStack(alignment: .leading, spacing: 6) {
                        if state.gitflow?.initialized == true {
                            // Long label does not fit at the sidebar's minimum width; fall back to a short one.
                            ViewThatFits(in: .horizontal) {
                                Button("Start Feature / Release / Hotfix") {
                                    state.actionSheet = .gitflowStart
                                }
                                .fixedSize()
                                Button("Start GitFlow…") {
                                    state.actionSheet = .gitflowStart
                                }
                                .fixedSize()
                                .help("Start Feature / Release / Hotfix")
                            }
                            .buttonStyle(AppButtonStyle(.primary))
                            .controlSize(.small)
                        } else {
                            Button("Initialize GitFlow") {
                                state.actionSheet = .gitflowInit
                            }
                            .buttonStyle(AppButtonStyle(.primary))
                            .controlSize(.small)
                        }
                    }
                    .padding(.horizontal, 14).padding(.vertical, 6)
                }

                // GIT LFS
                sectionHeader(id: "lfs", icon: "externaldrive", title: "Git LFS", count: "\(state.lfsStatus?.trackedPatterns.count ?? 0)")
                if expanded.contains("lfs") {
                    VStack(alignment: .leading, spacing: 6) {
                        if state.lfsStatus?.installed == true {
                            HStack(spacing: 6) {
                                TextField("*.psd, *.bin", text: $lfsPattern)
                                    .appField()
                                Button("Track") {
                                    Task {
                                        guard let repo = state.activeRepoPath, !lfsPattern.isEmpty else { return }
                                        _ = try? await GitService.lfsTrack(repoPath: repo, pattern: lfsPattern)
                                        lfsPattern = ""
                                        await state.refreshCore()
                                    }
                                }
                                .controlSize(.small)
                                .fixedSize()
                            }
                            ForEach(state.lfsStatus?.trackedPatterns ?? [], id: \.self) { pat in
                                HStack {
                                    Text(pat)
                                        .font(AppFont.mono(11))
                                        .foregroundStyle(t.soft)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                    Spacer(minLength: 4)
                                    Button("Untrack") {
                                        Task {
                                            guard let repo = state.activeRepoPath else { return }
                                            _ = try? await GitService.lfsUntrack(repoPath: repo, pattern: pat)
                                            await state.refreshCore()
                                        }
                                    }
                                    .buttonStyle(AppButtonStyle(.text))
                                    .fixedSize()
                                }
                            }
                        } else {
                            Text("git-lfs not detected")
                                .font(AppFont.body(11))
                                .foregroundStyle(t.muted)
                        }
                    }
                    .padding(.horizontal, 14).padding(.vertical, 6)
                }
            }
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(t.panel)
        .overlay(alignment: .trailing) { Rectangle().fill(t.line).frame(width: 1) }
    }

    private func checkout(_ target: String) {
        Task {
            await state.runRecordedMutatingAction(label: "Checkout \(target)") {
                try await GitService.checkoutTarget(repoPath: state.activeRepoPath!, target: target)
            }
        }
    }

    @ViewBuilder
    private func sectionHeader(id: String, icon: String, title: String, count: String, first: Bool = false, onAdd: (() -> Void)? = nil) -> some View {
        let t = state.theme
        let isOpen = expanded.contains(id)
        HStack(spacing: 6) {
            Image(systemName: isOpen ? "chevron.down" : "chevron.right")
                .font(.system(size: 8, weight: .semibold))
                .foregroundStyle(t.muted)
                .frame(width: 10)
            Image(systemName: icon)
                .font(.system(size: 10.5, weight: .regular))
                .foregroundStyle(t.muted)
            AppLabel(title)
                .layoutPriority(-1)
            Text(count)
                .font(AppFont.mono(10))
                .foregroundStyle(t.muted)
                .lineLimit(1)
                .fixedSize()
            Spacer(minLength: 4)
            if let onAdd {
                Button(action: onAdd) {
                    Image(systemName: "plus").font(.system(size: 10, weight: .regular))
                }
                .buttonStyle(AppIconButtonStyle(size: 20))
                .help("Add")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .frame(height: 32)
        .overlay(alignment: .top) {
            if !first { Rectangle().fill(t.line).frame(height: 1) }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            if isOpen { expanded.remove(id) } else { expanded.insert(id) }
        }
    }
}

/// Sidebar list row: hairline-free, hover raised, selected = selection fill + 2px fg bar.
private struct SidebarRow<Content: View>: View {
    let selected: Bool
    let content: Content

    @State private var hovering = false

    init(selected: Bool = false, @ViewBuilder content: () -> Content) {
        self.selected = selected
        self.content = content()
    }

    var body: some View {
        content
            .padding(.horizontal, 14)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { AppRowBackground(selected: selected, hovered: hovering) }
            .contentShape(Rectangle())
            .onHover { inside in hovering = inside }
    }
}

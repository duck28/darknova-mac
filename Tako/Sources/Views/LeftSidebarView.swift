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
            VStack(alignment: .leading, spacing: 2) {
                if !state.branchFilter.isEmpty {
                    HStack {
                        Text("Filtered: \(state.branchFilter)")
                            .font(.system(size: 11))
                            .lineLimit(1)
                            .truncationMode(.tail)
                        Spacer(minLength: 4)
                        Button("Clear") {
                            state.branchFilter = ""
                            Task { await state.refreshCore() }
                        }
                        .font(.system(size: 11, weight: .semibold))
                        .buttonStyle(.plain)
                        .fixedSize()
                    }
                    .padding(6)
                    .background(t.accentTeal.opacity(0.15))
                    .foregroundStyle(t.accentTeal)
                    .clipShape(RoundedRectangle(cornerRadius: 5))
                    .padding(.horizontal, 8)
                    .padding(.top, 6)
                }

                // LOCAL BRANCHES
                sectionHeader(id: "local", icon: "laptopcomputer", title: "LOCAL", count: "\(localBranches.count)") {
                    state.actionSheet = .branch(startPoint: nil)
                }
                if expanded.contains("local") {
                    ForEach(localBranches) { br in
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.branch")
                                .font(.system(size: 10))
                                .foregroundStyle(br.isHead ? t.accentTeal : t.textMuted)
                            Text(br.name)
                                .font(.system(size: 12, weight: br.isHead ? .semibold : .regular))
                                .lineLimit(1)
                                .truncationMode(.tail)
                            Spacer(minLength: 4)
                            if br.ahead > 0 || br.behind > 0 {
                                Text("\(br.ahead > 0 ? "↑\(br.ahead)" : "")\(br.behind > 0 ? "↓\(br.behind)" : "")")
                                    .font(.system(size: 10))
                                    .foregroundStyle(t.textSecondary)
                                    .lineLimit(1)
                                    .fixedSize()
                            }
                        }
                        .padding(.horizontal, 14).padding(.vertical, 4)
                        .background(br.isHead ? t.accentTeal.opacity(0.14) : (state.branchFilter == br.name ? t.bgActive : .clear))
                        .foregroundStyle(br.isHead ? t.accentTeal : t.textPrimary)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                        .padding(.horizontal, 4)
                        .contentShape(Rectangle())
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
                sectionHeader(id: "remote", icon: "cloud", title: "REMOTE", count: "\(remoteBranches.count)") {
                    state.actionSheet = .remote
                }
                if expanded.contains("remote") {
                    ForEach(remoteBranches) { rb in
                        HStack(spacing: 6) {
                            Image(systemName: "cloud").font(.system(size: 10)).foregroundStyle(t.accentBlue)
                            Text(rb.name).font(.system(size: 12)).lineLimit(1).truncationMode(.tail)
                            Spacer(minLength: 4)
                        }
                        .padding(.horizontal, 14).padding(.vertical, 4)
                        .contentShape(Rectangle())
                        .onTapGesture(count: 2) { checkout(rb.name) }
                    }
                }

                // PULL REQUESTS
                sectionHeader(id: "prs", icon: "arrow.triangle.pull", title: "PULL REQUESTS", count: "\(state.pullRequests.count)")
                if expanded.contains("prs") {
                    ForEach(state.pullRequests) { pr in
                        VStack(alignment: .leading, spacing: 3) {
                            Text("#\(pr.number) \(pr.title)").font(.system(size: 11.5, weight: .medium)).lineLimit(1).truncationMode(.tail)
                            HStack {
                                Text(pr.sourceBranch).font(.system(size: 10)).foregroundStyle(t.textMuted).lineLimit(1).truncationMode(.tail)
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
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(t.accentTeal)
                                .buttonStyle(.plain)
                                .fixedSize()
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 14).padding(.vertical, 4)
                    }
                }

                // ISSUES
                sectionHeader(id: "issues", icon: "exclamationmark.circle", title: "ISSUES", count: "\(state.issues.count)")
                if expanded.contains("issues") {
                    ForEach(state.issues) { iss in
                        Button {
                            if let url = URL(string: iss.url) { NSWorkspace.shared.open(url) }
                        } label: {
                            HStack {
                                Text("#\(iss.number) \(iss.title)").font(.system(size: 11.5)).lineLimit(1).truncationMode(.tail)
                                Spacer(minLength: 4)
                                Image(systemName: "arrow.up.right.square").font(.system(size: 10)).foregroundStyle(t.textMuted)
                            }
                            .padding(.horizontal, 14).padding(.vertical, 4)
                        }
                        .buttonStyle(.plain)
                    }
                }

                // WORKTREES
                sectionHeader(id: "worktrees", icon: "folder.badge.gearshape", title: "WORKTREES", count: "\(state.worktrees.count)") {
                    state.actionSheet = .worktree
                }
                if expanded.contains("worktrees") {
                    ForEach(state.worktrees) { wt in
                        HStack {
                            Image(systemName: "arrow.branch").font(.system(size: 10)).foregroundStyle(wt.isMain ? t.accentTeal : t.accentPurple)
                            Text(wt.branch ?? String(wt.headSha.prefix(7))).font(.system(size: 12)).lineLimit(1).truncationMode(.tail)
                            Spacer(minLength: 4)
                            if !wt.isMain {
                                Button {
                                    Task {
                                        guard let repo = state.activeRepoPath else { return }
                                        _ = try? await GitService.removeWorktree(repoPath: repo, path: wt.path)
                                        await state.refreshCore()
                                    }
                                } label: { Image(systemName: "trash").font(.system(size: 10)).foregroundStyle(t.accentRed) }
                                .buttonStyle(.plain)
                                .fixedSize()
                            }
                        }
                        .padding(.horizontal, 14).padding(.vertical, 4)
                        .onTapGesture { Task { await state.openRepoTab(wt.path) } }
                    }
                }

                // TAGS
                sectionHeader(id: "tags", icon: "tag", title: "TAGS", count: "\(state.tags.count)") {
                    state.actionSheet = .tag(targetSha: nil)
                }
                if expanded.contains("tags") {
                    ForEach(state.tags) { tag in
                        HStack {
                            Image(systemName: "tag.fill").font(.system(size: 10)).foregroundStyle(t.accentAmber)
                            Text(tag.name).font(.system(size: 12)).lineLimit(1).truncationMode(.tail)
                            Spacer(minLength: 4)
                        }
                        .padding(.horizontal, 14).padding(.vertical, 4)
                        .onTapGesture(count: 2) { checkout(tag.name) }
                    }
                }

                // STASHES
                sectionHeader(id: "stashes", icon: "archivebox", title: "STASHES", count: "\(state.stashes.count)") {
                    state.actionSheet = .stash
                }
                if expanded.contains("stashes") {
                    ForEach(state.stashes) { st in
                        HStack {
                            Image(systemName: "archivebox.fill").font(.system(size: 10)).foregroundStyle(t.accentAmber)
                            Text(st.message).font(.system(size: 11.5)).lineLimit(1).truncationMode(.tail)
                            Spacer(minLength: 4)
                        }
                        .padding(.horizontal, 14).padding(.vertical, 4)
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
                sectionHeader(id: "submodules", icon: "shippingbox", title: "SUBMODULES", count: "\(state.submodules.count)") {
                    state.actionSheet = .submodule
                }
                if expanded.contains("submodules") {
                    ForEach(state.submodules) { sm in
                        HStack {
                            Text(sm.path).font(.system(size: 11.5)).lineLimit(1).truncationMode(.middle)
                            Spacer(minLength: 4)
                            Text(sm.status).font(.system(size: 10)).foregroundStyle(t.textMuted).lineLimit(1).fixedSize()
                        }
                        .padding(.horizontal, 14).padding(.vertical, 4)
                    }
                }

                // GITFLOW
                sectionHeader(id: "gitflow", icon: "point.topleft.down.curvedto.point.bottomright.up", title: "GITFLOW", count: (state.gitflow?.initialized == true) ? "ON" : "OFF")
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
                            .buttonStyle(.borderedProminent)
                            .tint(t.accentTeal)
                            .controlSize(.small)
                        } else {
                            Button("Initialize GitFlow") {
                                state.actionSheet = .gitflowInit
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(t.accentTeal)
                            .controlSize(.small)
                        }
                    }
                    .padding(.horizontal, 14).padding(.vertical, 6)
                }

                // GIT LFS
                sectionHeader(id: "lfs", icon: "externaldrive", title: "GIT LFS", count: "\(state.lfsStatus?.trackedPatterns.count ?? 0)")
                if expanded.contains("lfs") {
                    VStack(alignment: .leading, spacing: 6) {
                        if state.lfsStatus?.installed == true {
                            HStack {
                                TextField("*.psd, *.bin", text: $lfsPattern)
                                    .textFieldStyle(.roundedBorder)
                                    .font(.system(size: 11))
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
                                    Text(pat).font(.system(size: 11, design: .monospaced)).lineLimit(1).truncationMode(.middle)
                                    Spacer(minLength: 4)
                                    Button("Untrack") {
                                        Task {
                                            guard let repo = state.activeRepoPath else { return }
                                            _ = try? await GitService.lfsUntrack(repoPath: repo, pattern: pat)
                                            await state.refreshCore()
                                        }
                                    }
                                    .font(.system(size: 10)).foregroundStyle(t.accentRed).buttonStyle(.plain).fixedSize()
                                }
                            }
                        } else {
                            Text("git-lfs not detected").font(.system(size: 11)).foregroundStyle(t.textMuted)
                        }
                    }
                    .padding(.horizontal, 14).padding(.vertical, 6)
                }
            }
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(t.bgSidebar)
        .overlay(alignment: .trailing) { Rectangle().fill(t.borderSubtle).frame(width: 1) }
    }

    private func checkout(_ target: String) {
        Task {
            await state.runRecordedMutatingAction(label: "Checkout \(target)") {
                try await GitService.checkoutTarget(repoPath: state.activeRepoPath!, target: target)
            }
        }
    }

    @ViewBuilder
    private func sectionHeader(id: String, icon: String, title: String, count: String, onAdd: (() -> Void)? = nil) -> some View {
        let t = state.theme
        let isOpen = expanded.contains(id)
        HStack(spacing: 6) {
            Image(systemName: isOpen ? "chevron.down" : "chevron.right").font(.system(size: 9, weight: .bold))
            Image(systemName: icon).font(.system(size: 11))
            Text(title).font(.system(size: 10.5, weight: .semibold))
                .lineLimit(1)
                .truncationMode(.tail)
                .layoutPriority(-1)
            Text(count)
                .font(.system(size: 9.5))
                .lineLimit(1)
                .padding(.horizontal, 5).padding(.vertical, 1)
                .background(t.bgElevated)
                .clipShape(Capsule())
                .fixedSize()
            Spacer(minLength: 4)
            if let onAdd {
                Button(action: onAdd) {
                    Image(systemName: "plus").font(.system(size: 10, weight: .bold))
                }
                .buttonStyle(.plain)
                .fixedSize()
                .help("Add")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(t.textSecondary)
        .padding(.horizontal, 10).padding(.vertical, 6)
        .contentShape(Rectangle())
        .onTapGesture {
            if isOpen { expanded.remove(id) } else { expanded.insert(id) }
        }
    }
}

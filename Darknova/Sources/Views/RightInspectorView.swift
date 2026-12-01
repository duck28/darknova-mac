import SwiftUI
import AppKit

public struct RightInspectorView: View {
    @Environment(AppState.self) private var state
    @State private var summary = ""
    @State private var description = ""
    @State private var amend = false
    @State private var signCommits = false
    @State private var aiBusy = false
    @State private var committing = false

    public init() {}

    public var body: some View {
        let t = state.theme
        if state.selectedView == "commit", let commit = state.selectedCommit {
            VStack(spacing: 0) {
                HStack {
                    AppLabel("Commit")
                        .layoutPriority(-1)
                    Spacer(minLength: 4)
                    Button("Back to WIP") { state.selectWip() }
                        .buttonStyle(AppButtonStyle(.text))
                        .fixedSize()
                }
                .padding(.horizontal, 12)
                .frame(height: 32)
                .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }

                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Text(commit.shortSha)
                                .font(AppFont.mono(11.5))
                                .foregroundStyle(t.fg)
                                .padding(.horizontal, 6)
                                .frame(height: 20)
                                .overlay { Rectangle().strokeBorder(t.lineStrong, lineWidth: 1) }
                            Spacer(minLength: 4)
                            Button("Copy SHA") {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(commit.sha, forType: .string)
                                state.toast("info", "Copied SHA")
                            }
                            .buttonStyle(AppButtonStyle(.text))
                            .fixedSize()
                        }
                        Text(commit.subject)
                            .font(AppFont.heading(14))
                            .tracking(-0.2)
                            .foregroundStyle(t.fg)
                            .textSelection(.enabled)
                        if !commit.body.isEmpty {
                            Text(commit.body)
                                .font(AppFont.body(12))
                                .foregroundStyle(t.soft)
                                .textSelection(.enabled)
                        }
                        Text("\(commit.authorName) <\(commit.authorEmail)>")
                            .font(AppFont.body(11))
                            .foregroundStyle(t.muted)
                        if commit.gpgStatus == "G" {
                            Label("Verified signature (\(commit.gpgSigner))", systemImage: "checkmark.shield")
                                .font(AppFont.body(11))
                                .foregroundStyle(t.success)
                        }
                    }
                    .padding(12)
                }
                .frame(maxHeight: 170)
                .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }

                HStack {
                    AppLabel("Changed files")
                    Text("\(state.selectedCommitFiles.count)")
                        .font(AppFont.mono(10.5))
                        .foregroundStyle(t.muted)
                    Spacer(minLength: 4)
                }
                .padding(.horizontal, 12)
                .frame(height: 30)
                .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }

                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(state.selectedCommitFiles) { f in
                            InspectorFileRow {
                                HStack(spacing: 6) {
                                    Text(f.status)
                                        .font(AppFont.mono(10.5, weight: .bold))
                                        .foregroundStyle(t.soft)
                                        .frame(width: 14)
                                    Text(f.path)
                                        .font(AppFont.mono(11.5))
                                        .foregroundStyle(t.fg)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                    Spacer(minLength: 4)
                                    Text("+\(f.additions)")
                                        .font(AppFont.mono(10.5))
                                        .foregroundStyle(t.added)
                                        .fixedSize()
                                    Text("-\(f.deletions)")
                                        .font(AppFont.mono(10.5))
                                        .foregroundStyle(t.removed)
                                        .fixedSize()
                                }
                            }
                            .onTapGesture {
                                Task {
                                    await state.openDiff(SelectedDiffTarget(filePath: f.path, mode: commit.isStash ? "stash" : "commit", sha: commit.sha))
                                }
                            }
                            .contextMenu {
                                Button("View Blame") { Task { await state.openBlame(f.path, rev: commit.sha) } }
                                Button("File History") { Task { await state.openFileHistory(f.path) } }
                            }
                        }
                    }
                }
                .frame(maxHeight: .infinity)
            }
            .background(t.panel)
            .overlay(alignment: .leading) { Rectangle().fill(t.line).frame(width: 1) }
        } else {
            wipInspector
        }
    }

    private var wipInspector: some View {
        let t = state.theme
        let unstaged = (state.status?.unstaged ?? []) + (state.status?.untracked ?? [])
        let staged = state.status?.staged ?? []
        let conflicted = state.status?.conflicted ?? []
        let canCommit = !((staged.isEmpty && !amend) || summary.trimmingCharacters(in: .whitespaces).isEmpty)

        return VStack(spacing: 0) {
            if let op = state.status?.operation, op.kind != "none" {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        AppStatusDot(color: t.warning)
                        Text("\(op.kind.capitalized) in progress")
                            .font(AppFont.body(12, weight: .semibold))
                            .foregroundStyle(t.warning)
                    }
                    HStack(spacing: 8) {
                        Button("Continue") {
                            Task {
                                guard let repo = state.activeRepoPath else { return }
                                do {
                                    _ = try await GitService.continueOperation(repoPath: repo, kind: op.kind)
                                    await state.refreshCore()
                                    state.toast("success", "Continued \(op.kind)")
                                } catch { state.toast("error", error.localizedDescription) }
                            }
                        }
                        .disabled(!conflicted.isEmpty)
                        .buttonStyle(AppButtonStyle(.primary))
                        .controlSize(.small)

                        Button("Abort") {
                            Task {
                                guard let repo = state.activeRepoPath else { return }
                                _ = try? await GitService.abortOperation(repoPath: repo, kind: op.kind)
                                await state.refreshCore()
                            }
                        }
                        .buttonStyle(AppButtonStyle(.danger))
                        .controlSize(.small)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .leading) { Rectangle().fill(t.warning).frame(width: 2) }
                .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }
            }

            if !conflicted.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        AppLabel("Conflicted files", color: t.danger)
                        Text("\(conflicted.count)")
                            .font(AppFont.mono(10.5))
                            .foregroundStyle(t.danger)
                        Spacer(minLength: 4)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 30)
                    ForEach(conflicted) { f in
                        InspectorFileRow {
                            HStack(spacing: 6) {
                                AppStatusDot(color: t.danger)
                                Text(f.path)
                                    .font(AppFont.mono(11.5, weight: .medium))
                                    .foregroundStyle(t.fg)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                Spacer(minLength: 4)
                                AppBadge("Resolve", color: t.danger)
                            }
                        }
                        .onTapGesture { Task { await state.openConflictEditor(f.path) } }
                    }
                }
                .padding(.bottom, 4)
                .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }
            }

            // Unstaged
            HStack {
                AppLabel("Unstaged")
                    .layoutPriority(-1)
                Text("\(unstaged.count)")
                    .font(AppFont.mono(10.5))
                    .foregroundStyle(t.muted)
                Spacer(minLength: 4)
                if !unstaged.isEmpty {
                    Button("Stage all") {
                        Task {
                            guard let repo = state.activeRepoPath else { return }
                            try? await GitService.stageFiles(repoPath: repo, paths: [])
                            await state.refreshCore()
                        }
                    }
                    .buttonStyle(AppButtonStyle(.text))
                    .fixedSize()
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 30)
            .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }

            ScrollView {
                if unstaged.isEmpty {
                    Text("No unstaged files")
                        .font(AppFont.body(11.5))
                        .foregroundStyle(t.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(unstaged) { f in
                            InspectorFileRow {
                                HStack(spacing: 6) {
                                    Text(f.statusLabel == "untracked" ? "?" : String(f.statusLabel.prefix(1)).uppercased())
                                        .font(AppFont.mono(10.5, weight: .bold))
                                        .foregroundStyle(f.statusLabel == "deleted" ? t.removed : t.warning)
                                        .frame(width: 14)
                                    Text(f.path)
                                        .font(AppFont.mono(11.5))
                                        .foregroundStyle(t.fg)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                    Spacer(minLength: 4)
                                    Button {
                                        Task {
                                            guard let repo = state.activeRepoPath else { return }
                                            try? await GitService.stageFiles(repoPath: repo, paths: [f.path])
                                            await state.refreshCore()
                                        }
                                    } label: {
                                        Image(systemName: "plus").font(.system(size: 10, weight: .regular))
                                    }
                                    .buttonStyle(AppIconButtonStyle(size: 18))
                                    .help("Stage file")
                                }
                            }
                            .onTapGesture {
                                Task { await state.openDiff(SelectedDiffTarget(filePath: f.path, mode: f.statusLabel == "untracked" ? "untracked" : "unstaged", sha: nil)) }
                            }
                        }
                    }
                }
            }
            .frame(minHeight: 72, maxHeight: .infinity)

            // Staged
            HStack {
                AppLabel("Staged")
                    .layoutPriority(-1)
                Text("\(staged.count)")
                    .font(AppFont.mono(10.5))
                    .foregroundStyle(t.muted)
                Spacer(minLength: 4)
                if !staged.isEmpty {
                    Button("Unstage all") {
                        Task {
                            guard let repo = state.activeRepoPath else { return }
                            try? await GitService.unstageFiles(repoPath: repo, paths: [])
                            await state.refreshCore()
                        }
                    }
                    .buttonStyle(AppButtonStyle(.text))
                    .fixedSize()
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 30)
            .overlay(alignment: .top) { Rectangle().fill(t.line).frame(height: 1) }
            .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }

            ScrollView {
                if staged.isEmpty {
                    Text("No staged files")
                        .font(AppFont.body(11.5))
                        .foregroundStyle(t.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(staged) { f in
                            InspectorFileRow {
                                HStack(spacing: 6) {
                                    Text(String(f.statusLabel.prefix(1)).uppercased())
                                        .font(AppFont.mono(10.5, weight: .bold))
                                        .foregroundStyle(t.added)
                                        .frame(width: 14)
                                    Text(f.path)
                                        .font(AppFont.mono(11.5))
                                        .foregroundStyle(t.fg)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                    Spacer(minLength: 4)
                                    Button {
                                        Task {
                                            guard let repo = state.activeRepoPath else { return }
                                            try? await GitService.unstageFiles(repoPath: repo, paths: [f.path])
                                            await state.refreshCore()
                                        }
                                    } label: {
                                        Image(systemName: "minus").font(.system(size: 10, weight: .regular))
                                    }
                                    .buttonStyle(AppIconButtonStyle(size: 18))
                                    .help("Unstage file")
                                }
                            }
                            .onTapGesture {
                                Task { await state.openDiff(SelectedDiffTarget(filePath: f.path, mode: "staged", sha: nil)) }
                            }
                        }
                    }
                }
            }
            .frame(minHeight: 72, maxHeight: .infinity)

            // Commit composer
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    AppLabel("Commit message")
                        .layoutPriority(-1)
                    Spacer(minLength: 4)
                    Button {
                        Task {
                            guard let repo = state.activeRepoPath else { return }
                            aiBusy = true
                            do {
                                let res = try await AiCommitService.generateCommitMessage(repoPath: repo, ai: state.config.aiConfig)
                                summary = res.title
                                description = res.body
                                state.toast("success", "AI generated commit message")
                            } catch { state.toast("error", error.localizedDescription) }
                            aiBusy = false
                        }
                    } label: {
                        Label(aiBusy ? "Generating..." : "AI Generate", systemImage: "sparkles")
                    }
                    .disabled(aiBusy)
                    .buttonStyle(AppButtonStyle(.ghost))
                    .controlSize(.small)
                    .fixedSize()
                }

                HStack(spacing: 6) {
                    TextField("Summary (required)", text: $summary)
                        .textFieldStyle(.plain)
                        .font(AppFont.body(12))
                    Text("\(summary.count)")
                        .font(AppFont.mono(10))
                        .foregroundStyle(summary.count > 72 ? t.danger : (summary.count > 50 ? t.warning : t.muted))
                        .fixedSize()
                }
                .padding(.horizontal, 8)
                .frame(height: 28)
                .background(t.raised)
                .overlay { Rectangle().strokeBorder(t.lineStrong, lineWidth: 1) }

                TextEditor(text: $description)
                    .font(AppFont.body(12))
                    .frame(height: 60)
                    .appEditor()

                HStack {
                    Toggle("Amend", isOn: $amend)
                        .font(AppFont.body(11.5))
                    Spacer()
                    Toggle("GPG Sign", isOn: $signCommits)
                        .font(AppFont.body(11.5))
                }

                Button {
                    Task {
                        committing = true
                        await state.runRecordedMutatingAction(label: "Commit \"\(summary)\"") {
                            try await GitService.commitChanges(
                                repoPath: state.activeRepoPath!,
                                summary: summary,
                                description: description,
                                amend: amend,
                                sign: signCommits || (state.activeProfile?.signCommits ?? false),
                                profile: state.activeProfile
                            )
                        }
                        summary = ""; description = ""; amend = false; committing = false
                    }
                } label: {
                    Text(committing ? "Committing..." : "Commit \(staged.count) file(s)")
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(AppButtonStyle(.primary))
                .disabled(committing || !canCommit)
                .keyboardShortcut(.return, modifiers: .command)
            }
            .padding(12)
            .background(t.panel)
            .overlay(alignment: .top) { Rectangle().fill(t.line).frame(height: 1) }
        }
        .background(t.panel)
        .overlay(alignment: .leading) { Rectangle().fill(t.line).frame(width: 1) }
    }
}

/// File row in the inspector lists: hover raised, square hit area.
private struct InspectorFileRow<Content: View>: View {
    let content: Content

    @State private var hovering = false

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { AppRowBackground(selected: false, hovered: hovering) }
            .contentShape(Rectangle())
            .onHover { inside in hovering = inside }
    }
}

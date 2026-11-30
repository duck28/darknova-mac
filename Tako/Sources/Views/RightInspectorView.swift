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
                    Text("COMMIT INSPECTOR").font(.system(size: 11, weight: .semibold)).foregroundStyle(t.textSecondary)
                        .lineLimit(1).truncationMode(.tail).layoutPriority(-1)
                    Spacer(minLength: 4)
                    Button("Back to WIP") { state.selectWip() }
                        .font(.system(size: 11, weight: .medium)).foregroundStyle(t.accentTeal).buttonStyle(.plain)
                        .fixedSize()
                }
                .padding(.horizontal, 12).padding(.vertical, 8)
                .overlay(alignment: .bottom) { Rectangle().fill(t.borderSubtle).frame(height: 1) }

                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(commit.shortSha).font(.system(size: 11, design: .monospaced))
                                .padding(.horizontal, 6).padding(.vertical, 2).background(t.bgElevated).clipShape(RoundedRectangle(cornerRadius: 4))
                            Spacer(minLength: 4)
                            Button("Copy SHA") {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(commit.sha, forType: .string)
                                state.toast("info", "Copied SHA")
                            }
                            .font(.system(size: 11)).foregroundStyle(t.textSecondary).buttonStyle(.plain)
                            .fixedSize()
                        }
                        Text(commit.subject).font(.system(size: 13, weight: .semibold)).textSelection(.enabled)
                        if !commit.body.isEmpty {
                            Text(commit.body).font(.system(size: 11.5)).foregroundStyle(t.textSecondary).textSelection(.enabled)
                        }
                        Text("\(commit.authorName) <\(commit.authorEmail)>").font(.system(size: 11)).foregroundStyle(t.textMuted)
                        if commit.gpgStatus == "G" {
                            Label("Verified signature (\(commit.gpgSigner))", systemImage: "checkmark.shield.fill")
                                .font(.system(size: 11)).foregroundStyle(t.accentGreen)
                        }
                    }
                    .padding(12)
                }
                .frame(maxHeight: 170)
                .overlay(alignment: .bottom) { Rectangle().fill(t.borderSubtle).frame(height: 1) }

                HStack {
                    Text("CHANGED FILES (\(state.selectedCommitFiles.count))")
                        .font(.system(size: 10.5, weight: .semibold)).foregroundStyle(t.textSecondary)
                        .lineLimit(1).truncationMode(.tail)
                    Spacer(minLength: 4)
                }
                .padding(.horizontal, 12).padding(.vertical, 6)

                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(state.selectedCommitFiles) { f in
                            HStack(spacing: 6) {
                                Text(f.status).font(.system(size: 10, weight: .bold, design: .monospaced)).foregroundStyle(t.accentTeal).fixedSize()
                                Text(f.path).font(.system(size: 12)).lineLimit(1).truncationMode(.middle)
                                Spacer(minLength: 4)
                                Text("+\(f.additions)").font(.system(size: 10, design: .monospaced)).foregroundStyle(t.accentGreen).fixedSize()
                                Text("-\(f.deletions)").font(.system(size: 10, design: .monospaced)).foregroundStyle(t.accentRed).fixedSize()
                            }
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .contentShape(Rectangle())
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
            .background(t.bgInspector)
            .overlay(alignment: .leading) { Rectangle().fill(t.borderSubtle).frame(width: 1) }
        } else {
            wipInspector
        }
    }

    private var wipInspector: some View {
        let t = state.theme
        let unstaged = (state.status?.unstaged ?? []) + (state.status?.untracked ?? [])
        let staged = state.status?.staged ?? []
        let conflicted = state.status?.conflicted ?? []

        return VStack(spacing: 0) {
            if let op = state.status?.operation, op.kind != "none" {
                VStack(alignment: .leading, spacing: 6) {
                    Label("\(op.kind.capitalized) in progress", systemImage: "exclamationmark.triangle.fill")
                        .font(.system(size: 12, weight: .semibold)).foregroundStyle(t.accentAmber)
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
                        .buttonStyle(.borderedProminent).tint(t.accentGreen).controlSize(.small)

                        Button("Abort") {
                            Task {
                                guard let repo = state.activeRepoPath else { return }
                                _ = try? await GitService.abortOperation(repoPath: repo, kind: op.kind)
                                await state.refreshCore()
                            }
                        }
                        .buttonStyle(.borderedProminent).tint(t.accentRed).controlSize(.small)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(t.accentAmber.opacity(0.15))
                .overlay(alignment: .bottom) { Rectangle().fill(t.accentAmber).frame(height: 1) }
            }

            if !conflicted.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("CONFLICTED FILES (\(conflicted.count))")
                        .font(.system(size: 10.5, weight: .semibold)).foregroundStyle(t.accentRed)
                        .padding(.horizontal, 10).padding(.top, 6)
                    ForEach(conflicted) { f in
                        HStack {
                            Text(f.path).font(.system(size: 12, weight: .medium)).lineLimit(1).truncationMode(.middle)
                            Spacer(minLength: 4)
                            Text("Resolve")
                                .font(.system(size: 10, weight: .bold))
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(t.accentAmber).foregroundStyle(.black).clipShape(RoundedRectangle(cornerRadius: 4))
                                .fixedSize()
                        }
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(t.accentRed.opacity(0.14))
                        .onTapGesture { Task { await state.openConflictEditor(f.path) } }
                    }
                }
            }

            // Unstaged
            HStack {
                Text("UNSTAGED FILES (\(unstaged.count))").font(.system(size: 10.5, weight: .semibold)).foregroundStyle(t.textSecondary)
                    .lineLimit(1).truncationMode(.tail).layoutPriority(-1)
                Spacer(minLength: 4)
                if !unstaged.isEmpty {
                    Button("Stage all") {
                        Task {
                            guard let repo = state.activeRepoPath else { return }
                            try? await GitService.stageFiles(repoPath: repo, paths: [])
                            await state.refreshCore()
                        }
                    }
                    .font(.system(size: 11, weight: .medium)).foregroundStyle(t.accentGreen).buttonStyle(.plain)
                    .fixedSize()
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 6)
            .overlay(alignment: .bottom) { Rectangle().fill(t.borderSubtle).frame(height: 1) }

            ScrollView {
                if unstaged.isEmpty {
                    Text("No unstaged files")
                        .font(.system(size: 11.5))
                        .foregroundStyle(t.textMuted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                } else {
                    LazyVStack(spacing: 1) {
                        ForEach(unstaged) { f in
                            HStack(spacing: 6) {
                                Text(f.statusLabel == "untracked" ? "?" : String(f.statusLabel.prefix(1)).uppercased())
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundStyle(f.statusLabel == "deleted" ? t.accentRed : t.accentAmber)
                                    .fixedSize()
                                Text(f.path).font(.system(size: 12)).lineLimit(1).truncationMode(.middle)
                                Spacer(minLength: 4)
                                Button {
                                    Task {
                                        guard let repo = state.activeRepoPath else { return }
                                        try? await GitService.stageFiles(repoPath: repo, paths: [f.path])
                                        await state.refreshCore()
                                    }
                                } label: { Image(systemName: "plus").foregroundStyle(t.accentGreen) }
                                .buttonStyle(.plain)
                                .fixedSize()
                            }
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .contentShape(Rectangle())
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
                Text("STAGED FILES (\(staged.count))").font(.system(size: 10.5, weight: .semibold)).foregroundStyle(t.textSecondary)
                    .lineLimit(1).truncationMode(.tail).layoutPriority(-1)
                Spacer(minLength: 4)
                if !staged.isEmpty {
                    Button("Unstage all") {
                        Task {
                            guard let repo = state.activeRepoPath else { return }
                            try? await GitService.unstageFiles(repoPath: repo, paths: [])
                            await state.refreshCore()
                        }
                    }
                    .font(.system(size: 11, weight: .medium)).foregroundStyle(t.accentAmber).buttonStyle(.plain)
                    .fixedSize()
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 6)
            .overlay(alignment: .top) { Rectangle().fill(t.borderSubtle).frame(height: 1) }
            .overlay(alignment: .bottom) { Rectangle().fill(t.borderSubtle).frame(height: 1) }

            ScrollView {
                if staged.isEmpty {
                    Text("No staged files")
                        .font(.system(size: 11.5))
                        .foregroundStyle(t.textMuted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                } else {
                    LazyVStack(spacing: 1) {
                        ForEach(staged) { f in
                            HStack(spacing: 6) {
                                Text(String(f.statusLabel.prefix(1)).uppercased())
                                    .font(.system(size: 10, weight: .bold, design: .monospaced)).foregroundStyle(t.accentGreen)
                                    .fixedSize()
                                Text(f.path).font(.system(size: 12)).lineLimit(1).truncationMode(.middle)
                                Spacer(minLength: 4)
                                Button {
                                    Task {
                                        guard let repo = state.activeRepoPath else { return }
                                        try? await GitService.unstageFiles(repoPath: repo, paths: [f.path])
                                        await state.refreshCore()
                                    }
                                } label: { Image(systemName: "minus").foregroundStyle(t.accentAmber) }
                                .buttonStyle(.plain)
                                .fixedSize()
                            }
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                Task { await state.openDiff(SelectedDiffTarget(filePath: f.path, mode: "staged", sha: nil)) }
                            }
                        }
                    }
                }
            }
            .frame(minHeight: 72, maxHeight: .infinity)

            // Commit Composer
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("COMMIT MESSAGE").font(.system(size: 10.5, weight: .semibold)).foregroundStyle(t.textSecondary)
                        .lineLimit(1).truncationMode(.tail).layoutPriority(-1)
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
                            .font(.system(size: 11, weight: .medium))
                            .padding(.horizontal, 7).padding(.vertical, 3)
                            .background(t.accentPurple.opacity(0.18))
                            .foregroundStyle(t.accentPurple)
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                    }
                    .disabled(aiBusy)
                    .buttonStyle(.plain)
                    .fixedSize()
                }

                HStack {
                    TextField("Summary (required)", text: $summary)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                    Text("\(summary.count)")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(summary.count > 72 ? t.accentRed : (summary.count > 50 ? t.accentAmber : t.textMuted))
                        .fixedSize()
                }
                .padding(7)
                .background(t.bgInput)
                .overlay(RoundedRectangle(cornerRadius: 5).stroke(t.borderDefault, lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 5))

                TextEditor(text: $description)
                    .font(.system(size: 12))
                    .scrollContentBackground(.hidden)
                    .frame(height: 60)
                    .padding(5)
                    .background(t.bgInput)
                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(t.borderDefault, lineWidth: 1))
                    .clipShape(RoundedRectangle(cornerRadius: 5))

                HStack {
                    Toggle("Amend", isOn: $amend).toggleStyle(.checkbox).font(.system(size: 11.5))
                    Spacer()
                    Toggle("GPG Sign", isOn: $signCommits).toggleStyle(.checkbox).font(.system(size: 11.5))
                }
                .foregroundStyle(t.textSecondary)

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
                    Text(committing ? "Committing..." : "Commit changes (\(staged.count) file(s))")
                        .font(.system(size: 12, weight: .semibold))
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background((staged.isEmpty && !amend) || summary.trimmingCharacters(in: .whitespaces).isEmpty ? t.accentGreen.opacity(0.4) : t.accentGreen)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 5))
                }
                .disabled(committing || (staged.isEmpty && !amend) || summary.trimmingCharacters(in: .whitespaces).isEmpty)
                .buttonStyle(.plain)
                .keyboardShortcut(.return, modifiers: .command)
            }
            .padding(10)
            .background(t.bgChrome)
            .overlay(alignment: .top) { Rectangle().fill(t.borderSubtle).frame(height: 1) }
        }
        .background(t.bgInspector)
        .overlay(alignment: .leading) { Rectangle().fill(t.borderSubtle).frame(width: 1) }
    }
}

import SwiftUI

public struct DiffViewerView: View {
    @Environment(AppState.self) private var state
    @State private var splitMode = false
    @State private var selectedLinesByHunk: [Int: Set<Int>] = [:]

    public init() {}

    public var body: some View {
        let t = state.theme
        guard let target = state.diffTarget else { return AnyView(EmptyView()) }
        let canStage = target.mode == "unstaged" || target.mode == "staged"
        let isUnstaged = target.mode == "unstaged"

        return AnyView(
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Text(target.filePath).font(.system(size: 12, weight: .semibold, design: .monospaced)).lineLimit(1)
                    Text(state.centerMode == .blame ? "BLAME" : (state.centerMode == .history ? "HISTORY" : target.mode.uppercased()))
                        .font(.system(size: 10, weight: .bold))
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(t.bgElevated).foregroundStyle(t.accentTeal).clipShape(RoundedRectangle(cornerRadius: 4))
                    Spacer()

                    Button("Diff") { Task { await state.openDiff(target) } }.controlSize(.small)
                    Button("Blame") { Task { await state.openBlame(target.filePath, rev: target.sha) } }.controlSize(.small)
                    Button("History") { Task { await state.openFileHistory(target.filePath) } }.controlSize(.small)
                    if state.centerMode == .diff {
                        Button(splitMode ? "Unified" : "Split") { splitMode.toggle() }.controlSize(.small)
                    }
                    Button("Graph") { state.closeCenterOverlay() }.controlSize(.small)
                }
                .padding(.horizontal, 12).frame(height: 40)
                .background(t.bgChrome)
                .overlay(alignment: .bottom) { Rectangle().fill(t.borderSubtle).frame(height: 1) }

                if state.centerMode == .blame {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(state.blameLines) { line in
                                HStack(spacing: 8) {
                                    Text(line.author).frame(width: 110, alignment: .leading).lineLimit(1).foregroundStyle(t.textMuted)
                                    Text(line.shortSha).foregroundStyle(t.accentTeal)
                                    Text("\(line.lineNumber)").frame(width: 36, alignment: .trailing).foregroundStyle(t.textMuted)
                                    Text(line.content).frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .font(.system(size: 11.5, design: .monospaced))
                                .padding(.horizontal, 10).padding(.vertical, 2)
                            }
                        }
                    }
                    .background(t.bgCanvas)
                } else if state.centerMode == .history {
                    ScrollView {
                        LazyVStack(spacing: 6) {
                            ForEach(state.fileHistoryCommits) { c in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(c.subject).font(.system(size: 12, weight: .semibold))
                                        Text("\(c.authorName) · \(formatRelativeTime(c.authorTimestamp))").font(.system(size: 11)).foregroundStyle(t.textMuted)
                                    }
                                    Spacer()
                                    Text(c.shortSha).font(.system(size: 11.5, design: .monospaced)).foregroundStyle(t.accentTeal)
                                }
                                .padding(10)
                                .background(t.bgElevated)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                                .onTapGesture { Task { await state.openDiff(SelectedDiffTarget(filePath: target.filePath, mode: "commit", sha: c.sha)) } }
                            }
                        }
                        .padding(12)
                    }
                    .background(t.bgCanvas)
                } else if let diff = state.currentDiff {
                    ScrollView {
                        if diff.isBinary {
                            Text("Binary file changed — visual text diff unavailable.")
                                .foregroundStyle(t.textMuted).padding(30)
                        } else {
                            VStack(spacing: 12) {
                                ForEach(diff.hunks) { hunk in
                                    let sel = selectedLinesByHunk[hunk.index] ?? []
                                    VStack(spacing: 0) {
                                        HStack {
                                            Text(hunk.header).font(.system(size: 11, design: .monospaced)).foregroundStyle(t.accentBlue)
                                            Spacer()
                                            if canStage {
                                                if !sel.isEmpty {
                                                    Button(isUnstaged ? "Stage \(sel.count) Line(s)" : "Unstage \(sel.count) Line(s)") {
                                                        runHunk(hunk.index, action: isUnstaged ? "stage" : "unstage", lines: Array(sel))
                                                    }
                                                    .controlSize(.small)
                                                }
                                                if isUnstaged {
                                                    Button("Discard Hunk") { runHunk(hunk.index, action: "discard", lines: nil) }
                                                        .controlSize(.small).tint(t.accentRed)
                                                }
                                                Button(isUnstaged ? "Stage Hunk" : "Unstage Hunk") {
                                                    runHunk(hunk.index, action: isUnstaged ? "stage" : "unstage", lines: nil)
                                                }
                                                .controlSize(.small)
                                            }
                                        }
                                        .padding(8)
                                        .background(t.accentBlue.opacity(0.1))

                                        if !splitMode {
                                            ForEach(Array(hunk.lines.enumerated()), id: \.offset) { idx, line in
                                                let isMod = line.kind == "add" || line.kind == "del"
                                                let isSel = sel.contains(idx)
                                                HStack(spacing: 6) {
                                                    if canStage {
                                                        Image(systemName: isMod ? (isSel ? "checkmark.square.fill" : "square") : "")
                                                            .frame(width: 14)
                                                            .foregroundStyle(t.accentTeal)
                                                    }
                                                    Text(line.oldLine.map(String.init) ?? "").frame(width: 36, alignment: .trailing).foregroundStyle(t.textMuted)
                                                    Text(line.newLine.map(String.init) ?? "").frame(width: 36, alignment: .trailing).foregroundStyle(t.textMuted)
                                                    Text(line.kind == "add" ? "+" : (line.kind == "del" ? "-" : " ")).frame(width: 12)
                                                    Text(line.content).frame(maxWidth: .infinity, alignment: .leading)
                                                }
                                                .font(.system(size: 12, design: .monospaced))
                                                .padding(.horizontal, 6).padding(.vertical, 1)
                                                .background(isSel ? t.accentTeal.opacity(0.2) : (line.kind == "add" ? t.accentGreen.opacity(0.16) : (line.kind == "del" ? t.accentRed.opacity(0.16) : .clear)))
                                                .onTapGesture {
                                                    guard canStage, isMod else { return }
                                                    var cur = selectedLinesByHunk[hunk.index] ?? []
                                                    if cur.contains(idx) { cur.remove(idx) } else { cur.insert(idx) }
                                                    selectedLinesByHunk[hunk.index] = cur
                                                }
                                            }
                                        } else {
                                            HStack(alignment: .top, spacing: 0) {
                                                VStack(spacing: 0) {
                                                    ForEach(Array(hunk.lines.filter { $0.kind != "add" }.enumerated()), id: \.offset) { _, l in
                                                        HStack {
                                                            Text(l.oldLine.map(String.init) ?? "").frame(width: 32, alignment: .trailing).foregroundStyle(t.textMuted)
                                                            Text(l.content).frame(maxWidth: .infinity, alignment: .leading)
                                                        }
                                                        .font(.system(size: 11.5, design: .monospaced))
                                                        .padding(.horizontal, 6).padding(.vertical, 1)
                                                        .background(l.kind == "del" ? t.accentRed.opacity(0.16) : .clear)
                                                    }
                                                }
                                                Divider()
                                                VStack(spacing: 0) {
                                                    ForEach(Array(hunk.lines.filter { $0.kind != "del" }.enumerated()), id: \.offset) { _, l in
                                                        HStack {
                                                            Text(l.newLine.map(String.init) ?? "").frame(width: 32, alignment: .trailing).foregroundStyle(t.textMuted)
                                                            Text(l.content).frame(maxWidth: .infinity, alignment: .leading)
                                                        }
                                                        .font(.system(size: 11.5, design: .monospaced))
                                                        .padding(.horizontal, 6).padding(.vertical, 1)
                                                        .background(l.kind == "add" ? t.accentGreen.opacity(0.16) : .clear)
                                                    }
                                                }
                                            }
                                        }
                                    }
                                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(t.borderDefault, lineWidth: 1))
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                }
                            }
                            .padding(12)
                        }
                    }
                    .background(t.bgCanvas)
                }
            }
        )
    }

    private func runHunk(_ index: Int, action: String, lines: [Int]?) {
        Task {
            guard let repo = state.activeRepoPath, let target = state.diffTarget else { return }
            do {
                try await GitService.applyHunkAction(repoPath: repo, filePath: target.filePath, hunkIndex: index, action: action, lineIndices: lines)
                selectedLinesByHunk[index] = []
                await state.refreshCore()
                state.toast("success", "\(action) applied")
            } catch { state.toast("error", error.localizedDescription) }
        }
    }
}

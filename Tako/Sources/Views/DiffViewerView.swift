import SwiftUI

public struct DiffViewerView: View {
    @Environment(AppState.self) private var state
    @State private var splitMode = false
    @State private var selectedLinesByHunk: [Int: Set<Int>] = [:]

    public init() {}

    public var body: some View {
        let t = state.theme
        if let target = state.diffTarget {
            let canStage = target.mode == "unstaged" || target.mode == "staged"
            let isUnstaged = target.mode == "unstaged"

            GeometryReader { geo in
                let w = geo.size.width
                let compact = w < 540
                let effectiveSplit = splitMode && w >= 560

                VStack(spacing: 0) {
                    HStack(spacing: 6) {
                        Text(target.filePath)
                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Text(state.centerMode == .blame ? "BLAME" : (state.centerMode == .history ? "HISTORY" : target.mode.uppercased()))
                            .font(.system(size: 10, weight: .bold))
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(t.bgElevated).foregroundStyle(t.accentTeal).clipShape(RoundedRectangle(cornerRadius: 4))
                            .fixedSize()
                        Spacer(minLength: 4)

                        Button(compact ? "Diff" : "Diff") { Task { await state.openDiff(target) } }.controlSize(.small)
                        Button { Task { await state.openBlame(target.filePath, rev: target.sha) } } label: {
                            if compact {
                                Label("Blame", systemImage: "doc.text.magnifyingglass").labelStyle(.iconOnly)
                            } else {
                                Label("Blame", systemImage: "doc.text.magnifyingglass").labelStyle(.titleOnly)
                            }
                        }
                        .controlSize(.small)
                        .help("Blame")

                        Button { Task { await state.openFileHistory(target.filePath) } } label: {
                            if compact {
                                Label("History", systemImage: "clock.arrow.circlepath").labelStyle(.iconOnly)
                            } else {
                                Label("History", systemImage: "clock.arrow.circlepath").labelStyle(.titleOnly)
                            }
                        }
                        .controlSize(.small)
                        .help("File History")

                        if state.centerMode == .diff, w >= 560 {
                            Button(splitMode ? "Unified" : "Split") { splitMode.toggle() }.controlSize(.small)
                        }
                        Button { state.closeCenterOverlay() } label: {
                            if compact {
                                Label("Graph", systemImage: "xmark").labelStyle(.iconOnly)
                            } else {
                                Label("Graph", systemImage: "xmark").labelStyle(.titleAndIcon)
                            }
                        }
                        .controlSize(.small)
                        .help("Return to Commit Graph")
                    }
                    .padding(.horizontal, 12).frame(height: 40)
                    .background(t.bgChrome)
                    .overlay(alignment: .bottom) { Rectangle().fill(t.borderSubtle).frame(height: 1) }

                    if state.centerMode == .blame {
                        ScrollView([.horizontal, .vertical]) {
                            LazyVStack(alignment: .leading, spacing: 0) {
                                ForEach(state.blameLines) { line in
                                    HStack(spacing: 8) {
                                        Text(line.author)
                                            .frame(width: compact ? 80 : 110, alignment: .leading)
                                            .lineLimit(1)
                                            .foregroundStyle(t.textMuted)
                                        Text(line.shortSha).foregroundStyle(t.accentTeal)
                                        Text("\(line.lineNumber)").frame(width: 36, alignment: .trailing).foregroundStyle(t.textMuted)
                                        Text(line.content).fixedSize(horizontal: true, vertical: false)
                                    }
                                    .font(.system(size: 11.5, design: .monospaced))
                                    .padding(.horizontal, 10).padding(.vertical, 2)
                                }
                            }
                            .frame(minWidth: max(200, w - 16), alignment: .leading)
                        }
                        .background(t.bgCanvas)
                    } else if state.centerMode == .history {
                        ScrollView {
                            LazyVStack(spacing: 6) {
                                ForEach(state.fileHistoryCommits) { c in
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(c.subject).font(.system(size: 12, weight: .semibold)).lineLimit(1)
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
                            } else if diff.hunks.isEmpty {
                                Text("No textual changes in this view.")
                                    .foregroundStyle(t.textMuted).padding(30)
                            } else {
                                VStack(spacing: 12) {
                                    ForEach(diff.hunks) { hunk in
                                        let sel = selectedLinesByHunk[hunk.index] ?? []
                                        VStack(spacing: 0) {
                                            ViewThatFits(in: .horizontal) {
                                                hunkHeaderBar(hunk: hunk, canStage: canStage, isUnstaged: isUnstaged, sel: sel, theme: t)
                                                VStack(alignment: .leading, spacing: 6) {
                                                    Text(hunk.header).font(.system(size: 11, design: .monospaced)).foregroundStyle(t.accentBlue).lineLimit(1)
                                                    if canStage {
                                                        hunkActionButtons(hunkIndex: hunk.index, isUnstaged: isUnstaged, sel: sel, theme: t)
                                                    }
                                                }
                                                .frame(maxWidth: .infinity, alignment: .leading)
                                                .padding(8)
                                                .background(t.accentBlue.opacity(0.1))
                                            }

                                            if !effectiveSplit {
                                                ScrollView(.horizontal, showsIndicators: true) {
                                                    VStack(alignment: .leading, spacing: 0) {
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
                                                                Text(line.content).fixedSize(horizontal: true, vertical: false)
                                                            }
                                                            .frame(maxWidth: .infinity, alignment: .leading)
                                                            .font(.system(size: 12, design: .monospaced))
                                                            .padding(.horizontal, 6).padding(.vertical, 1)
                                                            .background(isSel ? t.accentTeal.opacity(0.2) : (line.kind == "add" ? t.accentGreen.opacity(0.16) : (line.kind == "del" ? t.accentRed.opacity(0.16) : .clear)))
                                                            .contentShape(Rectangle())
                                                            .onTapGesture {
                                                                guard canStage, isMod else { return }
                                                                var cur = selectedLinesByHunk[hunk.index] ?? []
                                                                if cur.contains(idx) { cur.remove(idx) } else { cur.insert(idx) }
                                                                selectedLinesByHunk[hunk.index] = cur
                                                            }
                                                        }
                                                    }
                                                    .frame(minWidth: max(200, w - 28), alignment: .leading)
                                                }
                                            } else {
                                                HStack(alignment: .top, spacing: 0) {
                                                    ScrollView(.horizontal, showsIndicators: true) {
                                                        VStack(alignment: .leading, spacing: 0) {
                                                            ForEach(Array(hunk.lines.filter { $0.kind != "add" }.enumerated()), id: \.offset) { _, l in
                                                                HStack {
                                                                    Text(l.oldLine.map(String.init) ?? "").frame(width: 32, alignment: .trailing).foregroundStyle(t.textMuted)
                                                                    Text(l.content).fixedSize(horizontal: true, vertical: false)
                                                                }
                                                                .frame(maxWidth: .infinity, alignment: .leading)
                                                                .font(.system(size: 11.5, design: .monospaced))
                                                                .padding(.horizontal, 6).padding(.vertical, 1)
                                                                .background(l.kind == "del" ? t.accentRed.opacity(0.16) : .clear)
                                                            }
                                                        }
                                                    }
                                                    .frame(maxWidth: .infinity)
                                                    Divider()
                                                    ScrollView(.horizontal, showsIndicators: true) {
                                                        VStack(alignment: .leading, spacing: 0) {
                                                            ForEach(Array(hunk.lines.filter { $0.kind != "del" }.enumerated()), id: \.offset) { _, l in
                                                                HStack {
                                                                    Text(l.newLine.map(String.init) ?? "").frame(width: 32, alignment: .trailing).foregroundStyle(t.textMuted)
                                                                    Text(l.content).fixedSize(horizontal: true, vertical: false)
                                                                }
                                                                .frame(maxWidth: .infinity, alignment: .leading)
                                                                .font(.system(size: 11.5, design: .monospaced))
                                                                .padding(.horizontal, 6).padding(.vertical, 1)
                                                                .background(l.kind == "add" ? t.accentGreen.opacity(0.16) : .clear)
                                                            }
                                                        }
                                                    }
                                                    .frame(maxWidth: .infinity)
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
            }
        }
    }

    @ViewBuilder
    private func hunkHeaderBar(hunk: DiffHunk, canStage: Bool, isUnstaged: Bool, sel: Set<Int>, theme t: TakoTheme) -> some View {
        HStack {
            Text(hunk.header).font(.system(size: 11, design: .monospaced)).foregroundStyle(t.accentBlue).lineLimit(1)
            Spacer()
            if canStage {
                hunkActionButtons(hunkIndex: hunk.index, isUnstaged: isUnstaged, sel: sel, theme: t)
            }
        }
        .padding(8)
        .background(t.accentBlue.opacity(0.1))
    }

    @ViewBuilder
    private func hunkActionButtons(hunkIndex: Int, isUnstaged: Bool, sel: Set<Int>, theme t: TakoTheme) -> some View {
        HStack(spacing: 6) {
            if !sel.isEmpty {
                Button(isUnstaged ? "Stage \(sel.count) Line(s)" : "Unstage \(sel.count) Line(s)") {
                    runHunk(hunkIndex, action: isUnstaged ? "stage" : "unstage", lines: Array(sel))
                }
                .controlSize(.small)
            }
            if isUnstaged {
                Button("Discard Hunk") { runHunk(hunkIndex, action: "discard", lines: nil) }
                    .controlSize(.small).tint(t.accentRed)
            }
            Button(isUnstaged ? "Stage Hunk" : "Unstage Hunk") {
                runHunk(hunkIndex, action: isUnstaged ? "stage" : "unstage", lines: nil)
            }
            .controlSize(.small)
        }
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

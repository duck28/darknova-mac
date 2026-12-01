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
                            .font(AppFont.mono(12, weight: .semibold))
                            .foregroundStyle(t.fg)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        AppBadge(state.centerMode == .blame ? "Blame" : (state.centerMode == .history ? "History" : target.mode))
                        Spacer(minLength: 4)

                        Button("Diff") { Task { await state.openDiff(target) } }
                        Button { Task { await state.openBlame(target.filePath, rev: target.sha) } } label: {
                            if compact {
                                Label("Blame", systemImage: "doc.text.magnifyingglass").labelStyle(.iconOnly)
                            } else {
                                Label("Blame", systemImage: "doc.text.magnifyingglass").labelStyle(.titleOnly)
                            }
                        }
                        .help("Blame")

                        Button { Task { await state.openFileHistory(target.filePath) } } label: {
                            if compact {
                                Label("History", systemImage: "clock.arrow.circlepath").labelStyle(.iconOnly)
                            } else {
                                Label("History", systemImage: "clock.arrow.circlepath").labelStyle(.titleOnly)
                            }
                        }
                        .help("File History")

                        if state.centerMode == .diff, w >= 560 {
                            Button(splitMode ? "Unified" : "Split") { splitMode.toggle() }
                        }
                        Button { state.closeCenterOverlay() } label: {
                            if compact {
                                Label("Graph", systemImage: "xmark").labelStyle(.iconOnly)
                            } else {
                                Label("Graph", systemImage: "xmark").labelStyle(.titleAndIcon)
                            }
                        }
                        .help("Return to Commit Graph")
                    }
                    .controlSize(.small)
                    .padding(.horizontal, 12)
                    .frame(height: 40)
                    .background(t.panel)
                    .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }

                    if state.centerMode == .blame {
                        ScrollView([.horizontal, .vertical]) {
                            LazyVStack(alignment: .leading, spacing: 0) {
                                ForEach(state.blameLines) { line in
                                    HStack(spacing: 10) {
                                        Text(line.author)
                                            .frame(width: compact ? 80 : 110, alignment: .leading)
                                            .lineLimit(1)
                                            .foregroundStyle(t.muted)
                                        Text(line.shortSha).foregroundStyle(t.soft)
                                        Text("\(line.lineNumber)").frame(width: 36, alignment: .trailing).foregroundStyle(t.muted)
                                        Text(line.content).foregroundStyle(t.fg).fixedSize(horizontal: true, vertical: false)
                                    }
                                    .font(AppFont.mono(11.5))
                                    .padding(.horizontal, 10).padding(.vertical, 2)
                                }
                            }
                            .frame(minWidth: max(200, w - 16), alignment: .leading)
                        }
                        .background(t.bg)
                    } else if state.centerMode == .history {
                        ScrollView {
                            LazyVStack(spacing: 0) {
                                ForEach(state.fileHistoryCommits) { c in
                                    Button {
                                        Task { await state.openDiff(SelectedDiffTarget(filePath: target.filePath, mode: "commit", sha: c.sha)) }
                                    } label: {
                                        HStack {
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(c.subject)
                                                    .font(AppFont.body(12, weight: .semibold))
                                                    .foregroundStyle(t.fg)
                                                    .lineLimit(1)
                                                Text("\(c.authorName) · \(formatRelativeTime(c.authorTimestamp))")
                                                    .font(AppFont.body(11))
                                                    .foregroundStyle(t.muted)
                                            }
                                            Spacer()
                                            Text(c.shortSha)
                                                .font(AppFont.mono(11.5))
                                                .foregroundStyle(t.soft)
                                        }
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 9)
                                        .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }
                                    }
                                    .buttonStyle(AppRowButtonStyle())
                                }
                            }
                        }
                        .background(t.bg)
                    } else if let diff = state.currentDiff {
                        ScrollView {
                            if diff.isBinary {
                                Text("Binary file changed — visual text diff unavailable.")
                                    .font(AppFont.body(12))
                                    .foregroundStyle(t.muted).padding(30)
                            } else if diff.hunks.isEmpty {
                                Text("No textual changes in this view.")
                                    .font(AppFont.body(12))
                                    .foregroundStyle(t.muted).padding(30)
                            } else {
                                VStack(spacing: 12) {
                                    ForEach(diff.hunks) { hunk in
                                        let sel = selectedLinesByHunk[hunk.index] ?? []
                                        VStack(spacing: 0) {
                                            ViewThatFits(in: .horizontal) {
                                                hunkHeaderBar(hunk: hunk, canStage: canStage, isUnstaged: isUnstaged, sel: sel, theme: t)
                                                VStack(alignment: .leading, spacing: 6) {
                                                    Text(hunk.header).font(AppFont.mono(11)).foregroundStyle(t.muted).lineLimit(1)
                                                    if canStage {
                                                        hunkActionButtons(hunkIndex: hunk.index, isUnstaged: isUnstaged, sel: sel, theme: t)
                                                    }
                                                }
                                                .frame(maxWidth: .infinity, alignment: .leading)
                                                .padding(8)
                                                .background(t.panel)
                                                .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }
                                            }

                                            if !effectiveSplit {
                                                ScrollView(.horizontal, showsIndicators: true) {
                                                    VStack(alignment: .leading, spacing: 0) {
                                                        ForEach(Array(hunk.lines.enumerated()), id: \.offset) { idx, line in
                                                            let isMod = line.kind == "add" || line.kind == "del"
                                                            let isSel = sel.contains(idx)
                                                            let lineColor: Color = line.kind == "add" ? t.added : (line.kind == "del" ? t.removed : t.fg)
                                                            let lineFill: Color = isSel ? t.selection : (line.kind == "add" ? t.addedBg : (line.kind == "del" ? t.removedBg : Color.clear))
                                                            HStack(spacing: 6) {
                                                                if canStage {
                                                                    Image(systemName: isMod ? (isSel ? "checkmark.square.fill" : "square") : "")
                                                                        .font(.system(size: 10, weight: .regular))
                                                                        .frame(width: 14)
                                                                        .foregroundStyle(isSel ? t.fg : t.muted)
                                                                }
                                                                Text(line.oldLine.map(String.init) ?? "").frame(width: 36, alignment: .trailing).foregroundStyle(t.muted)
                                                                Text(line.newLine.map(String.init) ?? "").frame(width: 36, alignment: .trailing).foregroundStyle(t.muted)
                                                                Text(line.kind == "add" ? "+" : (line.kind == "del" ? "-" : " ")).frame(width: 12).foregroundStyle(lineColor)
                                                                Text(line.content).foregroundStyle(lineColor).fixedSize(horizontal: true, vertical: false)
                                                            }
                                                            .frame(maxWidth: .infinity, alignment: .leading)
                                                            .font(AppFont.mono(12))
                                                            .padding(.horizontal, 6).padding(.vertical, 1)
                                                            .background(lineFill)
                                                            .overlay(alignment: .leading) {
                                                                if isSel { Rectangle().fill(t.fg).frame(width: 2) }
                                                            }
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
                                                                    Text(l.oldLine.map(String.init) ?? "").frame(width: 32, alignment: .trailing).foregroundStyle(t.muted)
                                                                    Text(l.content).foregroundStyle(l.kind == "del" ? t.removed : t.fg).fixedSize(horizontal: true, vertical: false)
                                                                }
                                                                .frame(maxWidth: .infinity, alignment: .leading)
                                                                .font(AppFont.mono(11.5))
                                                                .padding(.horizontal, 6).padding(.vertical, 1)
                                                                .background(l.kind == "del" ? t.removedBg : Color.clear)
                                                            }
                                                        }
                                                    }
                                                    .frame(maxWidth: .infinity)
                                                    Rectangle().fill(t.line).frame(width: 1)
                                                    ScrollView(.horizontal, showsIndicators: true) {
                                                        VStack(alignment: .leading, spacing: 0) {
                                                            ForEach(Array(hunk.lines.filter { $0.kind != "del" }.enumerated()), id: \.offset) { _, l in
                                                                HStack {
                                                                    Text(l.newLine.map(String.init) ?? "").frame(width: 32, alignment: .trailing).foregroundStyle(t.muted)
                                                                    Text(l.content).foregroundStyle(l.kind == "add" ? t.added : t.fg).fixedSize(horizontal: true, vertical: false)
                                                                }
                                                                .frame(maxWidth: .infinity, alignment: .leading)
                                                                .font(AppFont.mono(11.5))
                                                                .padding(.horizontal, 6).padding(.vertical, 1)
                                                                .background(l.kind == "add" ? t.addedBg : Color.clear)
                                                            }
                                                        }
                                                    }
                                                    .frame(maxWidth: .infinity)
                                                }
                                            }
                                        }
                                        .overlay { Rectangle().strokeBorder(t.line, lineWidth: 1) }
                                    }
                                }
                                .padding(12)
                            }
                        }
                        .background(t.bg)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func hunkHeaderBar(hunk: DiffHunk, canStage: Bool, isUnstaged: Bool, sel: Set<Int>, theme t: AppTheme) -> some View {
        HStack {
            Text(hunk.header).font(AppFont.mono(11)).foregroundStyle(t.muted).lineLimit(1)
            Spacer()
            if canStage {
                hunkActionButtons(hunkIndex: hunk.index, isUnstaged: isUnstaged, sel: sel, theme: t)
            }
        }
        .padding(8)
        .background(t.panel)
        .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }
    }

    @ViewBuilder
    private func hunkActionButtons(hunkIndex: Int, isUnstaged: Bool, sel: Set<Int>, theme t: AppTheme) -> some View {
        HStack(spacing: 6) {
            if !sel.isEmpty {
                Button(isUnstaged ? "Stage \(sel.count) Line(s)" : "Unstage \(sel.count) Line(s)") {
                    runHunk(hunkIndex, action: isUnstaged ? "stage" : "unstage", lines: Array(sel))
                }
            }
            if isUnstaged {
                Button("Discard Hunk") { runHunk(hunkIndex, action: "discard", lines: nil) }
                    .buttonStyle(AppButtonStyle(.danger))
            }
            Button(isUnstaged ? "Stage Hunk" : "Unstage Hunk") {
                runHunk(hunkIndex, action: isUnstaged ? "stage" : "unstage", lines: nil)
            }
            .buttonStyle(AppButtonStyle(.primary))
        }
        .controlSize(.small)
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

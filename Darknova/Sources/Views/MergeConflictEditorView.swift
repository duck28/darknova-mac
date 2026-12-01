import SwiftUI

public struct MergeConflictEditorView: View {
    @Environment(AppState.self) private var state
    @State private var choices: [Int: [String]] = [:] // block index -> ordered ["ours", "theirs"]
    @State private var manualOutput: String?
    @State private var saving = false

    public init() {}

    public var body: some View {
        let t = state.theme
        if let data = state.conflictData {
            let computed = computeOutput(data: data)
            let output = manualOutput ?? computed

            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                let stackVertically = w < 600
                let outputHeight = min(max(130, h * 0.36), 280)

                VStack(spacing: 0) {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 8) {
                            conflictTitle(data: data, theme: t)
                            Spacer()
                            conflictButtons(data: data, output: output, theme: t)
                        }
                        VStack(alignment: .leading, spacing: 6) {
                            conflictTitle(data: data, theme: t)
                            conflictButtons(data: data, output: output, theme: t)
                        }
                    }
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(t.panel)
                    .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }

                    Group {
                        if stackVertically {
                            VSplitView {
                                oursPane(data: data, theme: t)
                                theirsPane(data: data, theme: t)
                            }
                        } else {
                            HSplitView {
                                oursPane(data: data, theme: t)
                                theirsPane(data: data, theme: t)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(t.bg)

                    VStack(spacing: 0) {
                        HStack {
                            AppLabel("Output — editable result")
                            Spacer()
                            if manualOutput != nil {
                                Button("Reset to block selections") { manualOutput = nil }
                                    .buttonStyle(AppButtonStyle(.text))
                            }
                        }
                        .padding(.horizontal, 12)
                        .frame(height: 30)
                        .background(t.panel)
                        .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }

                        TextEditor(text: Binding(
                            get: { output },
                            set: { manualOutput = $0 }
                        ))
                        .font(AppFont.mono(12))
                        .scrollContentBackground(.hidden)
                        .padding(6)
                        .background(t.raised)
                    }
                    .frame(height: outputHeight)
                    .overlay(alignment: .top) { Rectangle().fill(t.lineStrong).frame(height: 1) }
                }
            }
        }
    }

    @ViewBuilder
    private func conflictTitle(data: ConflictFileData, theme t: AppTheme) -> some View {
        HStack(spacing: 8) {
            AppBadge("3-way merge", color: t.warning)
            Text(data.path)
                .font(AppFont.mono(12, weight: .semibold))
                .foregroundStyle(t.fg)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }

    @ViewBuilder
    private func conflictButtons(data: ConflictFileData, output: String, theme t: AppTheme) -> some View {
        HStack(spacing: 6) {
            Button("All Current") { applyAll(["ours"], data: data) }
            Button("All Incoming") { applyAll(["theirs"], data: data) }
            Button("Both") { applyAll(["ours", "theirs"], data: data) }
            Button(saving ? "Saving..." : "Save & Mark Resolved") {
                Task {
                    guard let repo = state.activeRepoPath else { return }
                    saving = true
                    do {
                        try await GitService.resolveConflictFile(repoPath: repo, filePath: data.path, resolvedContent: output)
                        await state.refreshCore()
                        state.closeCenterOverlay()
                        state.toast("success", "Resolved & staged \(data.path)")
                    } catch { state.toast("error", error.localizedDescription) }
                    saving = false
                }
            }
            .buttonStyle(AppButtonStyle(.primary)).disabled(saving)
            Button("Cancel") { state.closeCenterOverlay() }
        }
        .controlSize(.small)
    }

    @ViewBuilder
    private func oursPane(data: ConflictFileData, theme t: AppTheme) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                AppLabel("Current")
                Text(data.oursLabel)
                    .font(AppFont.mono(11))
                    .foregroundStyle(t.soft)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .frame(height: 30)
            .background(t.panel)
            .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(data.blocks) { block in
                        let checked = (choices[block.index] ?? ["ours"]).contains("ours")
                        VStack(alignment: .leading, spacing: 6) {
                            Toggle("Conflict \(block.index + 1) — Take Current", isOn: Binding(
                                get: { checked },
                                set: { _ in toggleSide(block.index, side: "ours") }
                            ))
                            .font(AppFont.body(11, weight: .semibold))
                            ScrollView(.horizontal, showsIndicators: false) {
                                Text(block.oursLines.joined(separator: "\n"))
                                    .font(AppFont.mono(11.5))
                                    .foregroundStyle(t.fg)
                                    .fixedSize(horizontal: true, vertical: false)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                        .background(checked ? t.selection : Color.clear)
                        .overlay { Rectangle().strokeBorder(checked ? t.fg : t.line, lineWidth: 1) }
                    }
                }
                .padding(8)
            }
        }
        .frame(minWidth: 180, minHeight: 110)
    }

    @ViewBuilder
    private func theirsPane(data: ConflictFileData, theme t: AppTheme) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                AppLabel("Incoming")
                Text(data.theirsLabel)
                    .font(AppFont.mono(11))
                    .foregroundStyle(t.soft)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .frame(height: 30)
            .background(t.panel)
            .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(data.blocks) { block in
                        let checked = (choices[block.index] ?? ["ours"]).contains("theirs")
                        VStack(alignment: .leading, spacing: 6) {
                            Toggle("Conflict \(block.index + 1) — Take Incoming", isOn: Binding(
                                get: { checked },
                                set: { _ in toggleSide(block.index, side: "theirs") }
                            ))
                            .font(AppFont.body(11, weight: .semibold))
                            ScrollView(.horizontal, showsIndicators: false) {
                                Text(block.theirsLines.joined(separator: "\n"))
                                    .font(AppFont.mono(11.5))
                                    .foregroundStyle(t.fg)
                                    .fixedSize(horizontal: true, vertical: false)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                        .background(checked ? t.selection : Color.clear)
                        .overlay { Rectangle().strokeBorder(checked ? t.fg : t.line, lineWidth: 1) }
                    }
                }
                .padding(8)
            }
        }
        .frame(minWidth: 180, minHeight: 110)
    }

    private func toggleSide(_ idx: Int, side: String) {
        manualOutput = nil
        var cur = choices[idx] ?? ["ours"]
        if let pos = cur.firstIndex(of: side) { cur.remove(at: pos) }
        else { cur.append(side) }
        choices[idx] = cur
    }

    private func applyAll(_ order: [String], data: ConflictFileData) {
        manualOutput = nil
        var next: [Int: [String]] = [:]
        for b in data.blocks { next[b.index] = order }
        choices = next
    }

    private func computeOutput(data: ConflictFileData) -> String {
        let lines = data.workingContent.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        var out: [String] = []
        var cursor = 0
        for b in data.blocks {
            while cursor < b.startLine && cursor < lines.count { out.append(lines[cursor]); cursor += 1 }
            let ch = choices[b.index] ?? ["ours"]
            if ch.isEmpty {
                for k in b.startLine...min(b.endLine, lines.count - 1) { out.append(lines[k]) }
            } else {
                for side in ch { out.append(contentsOf: side == "ours" ? b.oursLines : b.theirsLines) }
            }
            cursor = b.endLine + 1
        }
        while cursor < lines.count { out.append(lines[cursor]); cursor += 1 }
        return out.joined(separator: "\n")
    }
}

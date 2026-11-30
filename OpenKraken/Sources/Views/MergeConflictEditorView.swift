import SwiftUI

public struct MergeConflictEditorView: View {
    @Environment(AppState.self) private var state
    @State private var choices: [Int: [String]] = [:] // block index -> ordered ["ours", "theirs"]
    @State private var manualOutput: String?
    @State private var saving = false

    public init() {}

    public var body: some View {
        let t = state.theme
        guard let data = state.conflictData else { return AnyView(EmptyView()) }
        let computed = computeOutput(data: data)
        let output = manualOutput ?? computed

        return AnyView(
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Text("3-WAY MERGE").font(.system(size: 10, weight: .bold))
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(t.accentAmber).foregroundStyle(.black).clipShape(RoundedRectangle(cornerRadius: 4))
                    Text(data.path).font(.system(size: 12, weight: .semibold, design: .monospaced)).lineLimit(1)
                    Spacer()
                    Button("All Current") { applyAll(["ours"], data: data) }.controlSize(.small)
                    Button("All Incoming") { applyAll(["theirs"], data: data) }.controlSize(.small)
                    Button("Both") { applyAll(["ours", "theirs"], data: data) }.controlSize(.small)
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
                    .buttonStyle(.borderedProminent).tint(t.accentGreen).controlSize(.small).disabled(saving)
                    Button("Cancel") { state.closeCenterOverlay() }.controlSize(.small)
                }
                .padding(.horizontal, 12).frame(height: 42)
                .background(t.bgChrome)
                .overlay(alignment: .bottom) { Rectangle().fill(t.borderSubtle).frame(height: 1) }

                HSplitView {
                    // Left: Ours
                    VStack(spacing: 0) {
                        Text("Current (\(data.oursLabel))")
                            .font(.system(size: 11.5, weight: .semibold)).foregroundStyle(t.accentTeal)
                            .frame(maxWidth: .infinity, alignment: .leading).padding(8).background(t.bgSidebar)
                        ScrollView {
                            VStack(spacing: 10) {
                                ForEach(data.blocks) { block in
                                    let checked = (choices[block.index] ?? ["ours"]).contains("ours")
                                    VStack(alignment: .leading, spacing: 4) {
                                        Toggle("Conflict #\(block.index + 1) — Take Current", isOn: Binding(
                                            get: { checked },
                                            set: { _ in toggleSide(block.index, side: "ours") }
                                        ))
                                        .font(.system(size: 11, weight: .semibold))
                                        Text(block.oursLines.joined(separator: "\n"))
                                            .font(.system(size: 11.5, design: .monospaced))
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                    .padding(8)
                                    .background(checked ? t.accentTeal.opacity(0.14) : t.bgElevated)
                                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(checked ? t.accentTeal : t.borderDefault, lineWidth: 1))
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                }
                            }
                            .padding(8)
                        }
                    }

                    // Right: Theirs
                    VStack(spacing: 0) {
                        Text("Incoming (\(data.theirsLabel))")
                            .font(.system(size: 11.5, weight: .semibold)).foregroundStyle(t.accentPurple)
                            .frame(maxWidth: .infinity, alignment: .leading).padding(8).background(t.bgSidebar)
                        ScrollView {
                            VStack(spacing: 10) {
                                ForEach(data.blocks) { block in
                                    let checked = (choices[block.index] ?? ["ours"]).contains("theirs")
                                    VStack(alignment: .leading, spacing: 4) {
                                        Toggle("Conflict #\(block.index + 1) — Take Incoming", isOn: Binding(
                                            get: { checked },
                                            set: { _ in toggleSide(block.index, side: "theirs") }
                                        ))
                                        .font(.system(size: 11, weight: .semibold))
                                        Text(block.theirsLines.joined(separator: "\n"))
                                            .font(.system(size: 11.5, design: .monospaced))
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                    .padding(8)
                                    .background(checked ? t.accentPurple.opacity(0.14) : t.bgElevated)
                                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(checked ? t.accentPurple : t.borderDefault, lineWidth: 1))
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                }
                            }
                            .padding(8)
                        }
                    }
                }
                .background(t.bgCanvas)

                VStack(spacing: 0) {
                    HStack {
                        Text("Output (Editable Result)").font(.system(size: 11.5, weight: .semibold))
                        Spacer()
                        if manualOutput != nil {
                            Button("Reset to block selections") { manualOutput = nil }
                                .font(.system(size: 11)).foregroundStyle(t.accentTeal).buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 10).padding(.vertical, 6).background(t.bgChrome)

                    TextEditor(text: Binding(
                        get: { output },
                        set: { manualOutput = $0 }
                    ))
                    .font(.system(size: 12, design: .monospaced))
                    .scrollContentBackground(.hidden)
                    .padding(6)
                    .background(t.bgInput)
                }
                .frame(height: 200)
                .overlay(alignment: .top) { Rectangle().fill(t.borderDefault).frame(height: 1) }
            }
        )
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

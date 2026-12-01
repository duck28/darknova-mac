import SwiftUI

struct EditableRebaseRow: Identifiable {
    var id: String { item.sha }
    let item: RebaseCommitItem
    var action: RebaseActionKind
    var message: String
}

public struct InteractiveRebaseView: View {
    @Environment(AppState.self) private var state
    @State private var rows: [EditableRebaseRow] = []
    @State private var running = false

    public init() {}

    public var body: some View {
        let t = state.theme
        guard let onto = state.rebaseOntoSha else { return AnyView(EmptyView()) }
        let actionOptions: [(RebaseActionKind, String)] = RebaseActionKind.allCases.map { ($0, $0.rawValue.uppercased()) }

        return AnyView(
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    AppBadge("Interactive rebase", color: t.fg, filled: true)
                    Text("Rebasing \(rows.count) commit(s) onto \(String(onto.prefix(7)))")
                        .font(AppFont.body(12))
                        .foregroundStyle(t.soft)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Spacer()
                    Button("Cancel") { state.closeCenterOverlay() }
                    Button(running ? "Rebasing..." : "Start Rebase") {
                        Task {
                            guard let repo = state.activeRepoPath else { return }
                            running = true
                            let steps = rows.map {
                                RebaseStep(action: $0.action, sha: $0.item.sha, message: ($0.action == .reword || $0.action == .squash) ? $0.message : nil)
                            }
                            do {
                                let res = try await GitService.startInteractiveRebase(repoPath: repo, ontoSha: onto, steps: steps, profile: state.activeProfile)
                                await state.refreshCore()
                                state.closeCenterOverlay()
                                state.toast(res.status == "completed" ? "success" : "info", res.message)
                            } catch { state.toast("error", error.localizedDescription) }
                            running = false
                        }
                    }
                    .buttonStyle(AppButtonStyle(.primary))
                    .disabled(running || rows.isEmpty)
                }
                .controlSize(.small)
                .padding(.horizontal, 12).frame(height: 44)
                .background(t.panel)
                .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }

                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(Array(rows.enumerated()), id: \.element.id) { idx, row in
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 10) {
                                    // Running number, mono
                                    Text(String(format: "%02d", idx + 1))
                                        .font(AppFont.mono(11))
                                        .foregroundStyle(t.muted)
                                        .frame(width: 22, alignment: .leading)

                                    AppMenuPicker(
                                        selection: Binding(
                                            get: { rows[idx].action },
                                            set: { rows[idx].action = $0 }
                                        ),
                                        options: actionOptions,
                                        width: 104
                                    )

                                    Text(row.item.shortSha)
                                        .font(AppFont.mono(11))
                                        .foregroundStyle(t.soft)
                                        .fixedSize()

                                    Text(row.item.subject)
                                        .font(AppFont.body(12, weight: .medium))
                                        .foregroundStyle(t.fg)
                                        .strikethrough(row.action == .drop)
                                        .lineLimit(1)
                                        .truncationMode(.tail)
                                        .frame(maxWidth: .infinity, alignment: .leading)

                                    Button { move(idx, idx - 1) } label: { Image(systemName: "arrow.up") }
                                        .buttonStyle(AppIconButtonStyle(size: 22))
                                        .disabled(idx == 0)
                                        .help("Move up")
                                    Button { move(idx, idx + 1) } label: { Image(systemName: "arrow.down") }
                                        .buttonStyle(AppIconButtonStyle(size: 22))
                                        .disabled(idx == rows.count - 1)
                                        .help("Move down")
                                }
                                if row.action == .reword || row.action == .squash {
                                    TextEditor(text: Binding(
                                        get: { rows[idx].message },
                                        set: { rows[idx].message = $0 }
                                    ))
                                    .font(AppFont.mono(11.5))
                                    .frame(height: 54)
                                    .appEditor()
                                    .padding(.leading, 32)
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .overlay(alignment: .leading) {
                                if row.action == .drop { Rectangle().fill(t.danger).frame(width: 2) }
                            }
                            .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }
                            .opacity(row.action == .drop ? 0.6 : 1)
                        }
                    }
                }
                .background(t.bg)
            }
            .onAppear {
                rows = state.rebaseCommits.map {
                    EditableRebaseRow(item: $0, action: .pick, message: $0.body.isEmpty ? $0.subject : "\($0.subject)\n\n\($0.body)")
                }
            }
        )
    }

    private func move(_ from: Int, _ to: Int) {
        guard to >= 0 && to < rows.count && from != to else { return }
        let item = rows.remove(at: from)
        rows.insert(item, at: to)
    }
}

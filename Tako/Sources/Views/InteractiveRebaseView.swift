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

        return AnyView(
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Text("INTERACTIVE REBASE").font(.system(size: 10.5, weight: .bold))
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(t.accentTeal).foregroundStyle(.black).clipShape(RoundedRectangle(cornerRadius: 4))
                        .fixedSize()
                    Text("Rebasing \(rows.count) commit(s) onto \(String(onto.prefix(7)))")
                        .font(.system(size: 12)).foregroundStyle(t.textSecondary).lineLimit(1).truncationMode(.tail)
                    Spacer()
                    Button("Cancel") { state.closeCenterOverlay() }.controlSize(.small)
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
                    .buttonStyle(.borderedProminent).tint(t.accentGreen).controlSize(.small).disabled(running || rows.isEmpty)
                }
                .padding(.horizontal, 12).frame(height: 44)
                .background(t.bgChrome)
                .overlay(alignment: .bottom) { Rectangle().fill(t.borderSubtle).frame(height: 1) }

                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(Array(rows.enumerated()), id: \.element.id) { idx, row in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 8) {
                                    Picker("", selection: Binding(
                                        get: { rows[idx].action },
                                        set: { rows[idx].action = $0 }
                                    )) {
                                        ForEach(RebaseActionKind.allCases, id: \.self) { act in
                                            Text(act.rawValue.uppercased()).tag(act)
                                        }
                                    }
                                    .frame(width: 96)

                                    Text(row.item.shortSha)
                                        .font(.system(size: 11, design: .monospaced))
                                        .padding(.horizontal, 6).padding(.vertical, 2)
                                        .background(t.accentTeal.opacity(0.16)).foregroundStyle(t.accentTeal).clipShape(RoundedRectangle(cornerRadius: 4))
                                        .fixedSize()

                                    Text(row.item.subject)
                                        .font(.system(size: 12, weight: .medium))
                                        .strikethrough(row.action == .drop)
                                        .lineLimit(1)
                                        .truncationMode(.tail)
                                        .frame(maxWidth: .infinity, alignment: .leading)

                                    Button { move(idx, idx - 1) } label: { Image(systemName: "arrow.up") }.disabled(idx == 0)
                                    Button { move(idx, idx + 1) } label: { Image(systemName: "arrow.down") }.disabled(idx == rows.count - 1)
                                }
                                if row.action == .reword || row.action == .squash {
                                    TextEditor(text: Binding(
                                        get: { rows[idx].message },
                                        set: { rows[idx].message = $0 }
                                    ))
                                    .font(.system(size: 11.5, design: .monospaced))
                                    .scrollContentBackground(.hidden)
                                    .frame(height: 54)
                                    .padding(4)
                                    .background(t.bgInput)
                                    .clipShape(RoundedRectangle(cornerRadius: 4))
                                }
                            }
                            .padding(10)
                            .background(t.bgElevated)
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(row.action == .drop ? t.accentRed : t.borderDefault, lineWidth: 1))
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .opacity(row.action == .drop ? 0.6 : 1)
                        }
                    }
                    .padding(16)
                }
                .background(t.bgCanvas)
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

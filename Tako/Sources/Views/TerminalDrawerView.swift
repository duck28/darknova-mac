import SwiftUI

struct ShellTabSession: Identifiable {
    let id = UUID()
    var title: String
    var output: String = ""
    var input: String = ""
}

public struct TerminalDrawerView: View {
    @Environment(AppState.self) private var state
    @State private var sessions: [ShellTabSession] = [ShellTabSession(title: "Shell 1")]
    @State private var activeId: UUID?

    public init() {}

    public var body: some View {
        let t = state.theme
        let currentIdx = sessions.firstIndex(where: { $0.id == activeId }) ?? 0

        VStack(spacing: 0) {
            HStack(spacing: 6) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(sessions) { s in
                            let isSel = s.id == (activeId ?? sessions.first?.id)
                            HStack(spacing: 6) {
                                Image(systemName: "terminal").font(.system(size: 11))
                                Text(s.title).font(.system(size: 11.5)).lineLimit(1)
                                if sessions.count > 1 {
                                    Button {
                                        sessions.removeAll { $0.id == s.id }
                                        activeId = sessions.first?.id
                                    } label: { Image(systemName: "xmark").font(.system(size: 9)) }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(isSel ? t.bgElevated : .clear)
                            .foregroundStyle(isSel ? t.accentTeal : t.textSecondary)
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                            .onTapGesture { activeId = s.id }
                        }
                        Button {
                            let item = ShellTabSession(title: "Shell \(sessions.count + 1)")
                            sessions.append(item)
                            activeId = item.id
                        } label: { Image(systemName: "plus").font(.system(size: 11)) }
                        .buttonStyle(.plain)
                    }
                }
                Spacer(minLength: 4)
                Button { state.terminalOpen = false } label: { Image(systemName: "xmark").font(.system(size: 12)) }
                    .buttonStyle(.plain)
            }
            .padding(.horizontal, 10).frame(height: 30)
            .background(t.bgChrome)
            .overlay(alignment: .top) { Rectangle().fill(t.borderDefault).frame(height: 1) }
            .overlay(alignment: .bottom) { Rectangle().fill(t.borderSubtle).frame(height: 1) }

            if sessions.indices.contains(currentIdx) {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(sessions[currentIdx].output.isEmpty ? "Ready in \(state.activeRepoPath ?? NSHomeDirectory())\n" : sessions[currentIdx].output)
                                .font(.system(size: 12, design: .monospaced))
                                .foregroundStyle(t.textPrimary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(10)
                                .textSelection(.enabled)
                            Color.clear.frame(height: 1).id("terminal-bottom")
                        }
                    }
                    .background(t.bgInput)
                    .onChange(of: sessions[currentIdx].output) { _, _ in
                        withAnimation(.easeOut(duration: 0.1)) {
                            proxy.scrollTo("terminal-bottom", anchor: .bottom)
                        }
                    }
                }

                HStack(spacing: 8) {
                    Text("$").font(.system(size: 12, weight: .bold, design: .monospaced)).foregroundStyle(t.accentTeal)
                    TextField("Run shell command (zsh)...", text: $sessions[currentIdx].input)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12, design: .monospaced))
                        .onSubmit { runCommand(at: currentIdx) }
                }
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(t.bgChrome)
                .overlay(alignment: .top) { Rectangle().fill(t.borderSubtle).frame(height: 1) }
            }
        }
        .onAppear { activeId = sessions.first?.id }
    }

    private func runCommand(at idx: Int) {
        let cmd = sessions[idx].input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cmd.isEmpty else { return }
        sessions[idx].input = ""
        sessions[idx].output += "$ \(cmd)\n"
        let cwd = state.activeRepoPath ?? NSHomeDirectory()
        Task {
            let out = try? await GitRunner.runRaw(executable: "/bin/zsh", repoPath: cwd, args: ["-lc", cmd])
            if let out {
                sessions[idx].output += out.stdout + out.stderr
            }
            await state.refreshCore()
        }
    }
}

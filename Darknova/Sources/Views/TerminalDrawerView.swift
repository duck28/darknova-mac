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
                    HStack(spacing: 0) {
                        ForEach(sessions) { s in
                            let isSel = s.id == (activeId ?? sessions.first?.id)
                            HStack(spacing: 6) {
                                Text(s.title)
                                    .font(AppFont.label)
                                    .textCase(.uppercase)
                                    .tracking(AppFont.labelTracking)
                                    .lineLimit(1)
                                if sessions.count > 1 {
                                    Button {
                                        sessions.removeAll { $0.id == s.id }
                                        activeId = sessions.first?.id
                                    } label: { Image(systemName: "xmark").font(.system(size: 8.5, weight: .semibold)) }
                                    .buttonStyle(AppIconButtonStyle(size: 16))
                                    .help("Close shell")
                                }
                            }
                            .padding(.horizontal, 10)
                            .frame(height: 30)
                            .foregroundStyle(isSel ? t.fg : t.muted)
                            .overlay(alignment: .bottom) {
                                if isSel { Rectangle().fill(t.fg).frame(height: 2) }
                            }
                            .contentShape(Rectangle())
                            .onTapGesture { activeId = s.id }
                        }
                        Button {
                            let item = ShellTabSession(title: "Shell \(sessions.count + 1)")
                            sessions.append(item)
                            activeId = item.id
                        } label: { Image(systemName: "plus").font(.system(size: 10.5, weight: .regular)) }
                        .buttonStyle(AppIconButtonStyle(size: 24))
                        .help("New shell")
                    }
                }
                Spacer(minLength: 4)
                Button { state.terminalOpen = false } label: { Image(systemName: "xmark").font(.system(size: 10.5, weight: .regular)) }
                    .buttonStyle(AppIconButtonStyle(size: 24))
                    .help("Close terminal")
            }
            .padding(.horizontal, 6).frame(height: 30)
            .background(t.panel)
            .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }

            if sessions.indices.contains(currentIdx) {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(sessions[currentIdx].output.isEmpty ? "Ready in \(state.activeRepoPath ?? NSHomeDirectory())\n" : sessions[currentIdx].output)
                                .font(AppFont.mono(12))
                                .foregroundStyle(t.fg)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(10)
                                .textSelection(.enabled)
                            Color.clear.frame(height: 1).id("terminal-bottom")
                        }
                    }
                    .background(t.bg)
                    .onChange(of: sessions[currentIdx].output) { _, _ in
                        withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.12)) {
                            proxy.scrollTo("terminal-bottom", anchor: .bottom)
                        }
                    }
                }

                HStack(spacing: 8) {
                    Text("$").font(AppFont.mono(12, weight: .bold)).foregroundStyle(t.muted)
                    TextField("Run shell command (zsh)...", text: $sessions[currentIdx].input)
                        .textFieldStyle(.plain)
                        .font(AppFont.mono(12))
                        .onSubmit { runCommand(at: currentIdx) }
                }
                .padding(.horizontal, 10).padding(.vertical, 7)
                .background(t.panel)
                .overlay(alignment: .top) { Rectangle().fill(t.line).frame(height: 1) }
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

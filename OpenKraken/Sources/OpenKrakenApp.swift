import SwiftUI

@main
struct OpenKrakenApp: App {
    @State private var appState = AppState()

    init() {
        if let exitCode = GitService.maybeHandleGitEditorCLI(CommandLine.arguments) {
            Foundation.exit(exitCode)
        }
    }

    var body: some Scene {
        WindowGroup {
            MainWindowView()
                .environment(appState)
                .frame(minWidth: 760, minHeight: 520)
        }
        .defaultSize(width: 1400, height: 880)
        .windowStyle(.titleBar)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Repository Tab") { appState.mainView = .newTab }
                    .keyboardShortcut("t", modifiers: .command)
                Button("Open Workspace (Scan Folder)...") { appState.openWorkspaceOpen = true }
                    .keyboardShortcut("o", modifiers: [.command, .shift])
            }
            CommandGroup(after: .toolbar) {
                Button("Command Palette...") { appState.commandPaletteOpen = true }
                    .keyboardShortcut("p", modifiers: .command)
                Button("Toggle Left Sidebar") { appState.leftSidebarVisible.toggle() }
                    .keyboardShortcut("b", modifiers: .command)
                Button("Toggle Right Inspector") { appState.rightInspectorVisible.toggle() }
                    .keyboardShortcut("i", modifiers: [.command, .option])
                Button("Toggle Terminal Drawer") { appState.terminalOpen.toggle() }
                    .keyboardShortcut("`", modifiers: .command)
                Button("Settings & Profiles...") { appState.settingsOpen = true }
                    .keyboardShortcut(",", modifiers: .command)
            }
        }
    }
}

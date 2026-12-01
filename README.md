# Darknova for Git™ — macOS (Swift / SwiftUI)

Native macOS desktop Git client with a multi-colored commit graph, visual merge and rebase tools, and every feature included—free and open source (MIT), no paywalls.

## Requirements
- macOS 14.0 (Sonoma) or later
- Xcode 15+ or Xcode Command Line Tools (`swift` 5.10+)
- System `git` CLI (`/usr/bin/git` or Homebrew `git`)

## Quick Build & Run

### Option 1: Build Standalone `.app` via `swiftc` (no XcodeGen required)
```bash
make app
open build/app/Darknova.app
```

### Option 2: Generate Xcode Project via XcodeGen
```bash
brew install xcodegen
make open
```

### Run Core Unit & Git Integration Tests
```bash
make test
```

## Features
- **Monochrome, square-cornered UI**: four-point star mark, Dark (default), Light and System themes, colour only where it carries data.
- **Interactive Commit Graph**: Multi-lane Canvas graph with square nodes and straight edges, `// WIP` top node, stash nodes, GPG badges, inline Local/Remote/Synced/Tag/Stash pills, commit context menus.
- **Staging & Diffs**: Unified & Split diffs, file/hunk/line staging, unstaging & discarding, Blame, and File History.
- **Visual 3-Way Merge Conflict Editor**: Current vs Incoming conflict block toggles + live editable Output.
- **Visual Interactive Rebase**: Reorder commits, `Pick`/`Reword`/`Edit`/`Squash`/`Fixup`/`Drop`, inline message editor, native CLI `--git-seq-editor` / `--git-msg-editor` hooks.
- **Open Workspace (Recursive Git Discovery)**: Pick a parent directory, scan recursively for `.git` repositories, filter & select repos, bulk Fetch All / Pull All.
- **Launchpad**: GitHub, GitLab & Gitea/Forgejo PRs, Issues, WIP across repos, PR creation & checkout.
- **Profile Avatars**: 8 minimalist sea creatures (Octopus, Manta Ray, Sea Turtle, Orca, Hammerhead, Jellyfish, Seahorse, Nautilus) + custom photo upload + initials.
- **AI Commit Messages**: Local Ollama, OpenAI, Anthropic, Google Gemini, or Custom OpenAI-compatible endpoints.
- **Worktrees, Submodules, Git LFS, GitFlow, Patches/Gists, Built-in Shell Drawer, Undo/Redo, Command Palette (`⌘P`)**.

## License
MIT — see [LICENSE](LICENSE).

---

Git and the Git logo are trademarks of Software Freedom Conservancy, Inc. Darknova is an independent project and is not affiliated with or endorsed by the Git project.

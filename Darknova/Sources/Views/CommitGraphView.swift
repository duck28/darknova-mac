import SwiftUI
import AppKit

public struct CommitGraphView: View {
    @Environment(AppState.self) private var state
    @State private var hoveredSha: String?

    private let rowHeight: CGFloat = 28
    private let laneWidth: CGFloat = 16
    private let padLeft: CGFloat = 14

    public init() {}

    public var body: some View {
        let t = state.theme
        let hasWip = (state.status?.dirtyCount ?? 0) > 0 || (state.status?.operation.kind ?? "none") != "none"
        let layout = computeCommitGraphLayout(commits: state.commits, hasWip: hasWip, headSha: state.status?.headSha)
        let graphColWidth = max(46, CGFloat(layout.maxLanes) * laneWidth + 20)

        GeometryReader { geo in
            let w = geo.size.width
            let showAuthor = w >= 640
            let showDate = w >= 480
            let showSha = w >= 360
            let maxPills = w >= 540 ? 4 : 2
            let pillMaxWidth: CGFloat = w >= 540 ? 130 : 88

            VStack(spacing: 0) {
                // Column header
                HStack(spacing: 6) {
                    AppLabel("Graph").frame(width: graphColWidth, alignment: .leading)
                    AppLabel("Branch / Commit").frame(maxWidth: .infinity, alignment: .leading)
                    if showAuthor { AppLabel("Author").frame(width: 130, alignment: .leading) }
                    if showDate { AppLabel("Date").frame(width: 72, alignment: .trailing) }
                    if showSha { AppLabel("SHA").frame(width: 68, alignment: .trailing) }
                }
                .padding(.horizontal, 12)
                .frame(height: 28)
                .background(t.panel)
                .overlay(alignment: .bottom) { Rectangle().fill(t.line).frame(height: 1) }

                if layout.rows.isEmpty {
                    VStack(spacing: 10) {
                        Text("NO COMMITS YET")
                            .font(AppFont.heading(26))
                            .tracking(-0.5)
                            .foregroundStyle(t.fg)
                        Text("Make the first commit from the inspector on the right.")
                            .font(AppFont.body(12))
                            .foregroundStyle(t.muted)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(t.bg)
                } else {
                    ScrollView {
                        ZStack(alignment: .topLeading) {
                            // Row contents (drawn first so the graph sits on top of row fills)
                            LazyVStack(spacing: 0) {
                                ForEach(layout.rows) { row in
                                    if row.isWip {
                                        let wipSelected = state.selectedView == "wip"
                                        HStack(spacing: 8) {
                                            Spacer().frame(width: graphColWidth)
                                            AppBadge("WIP", color: t.warning)
                                            Text("\((state.status?.dirtyCount ?? 0)) uncommitted change(s) on \(state.status?.headBranch ?? "HEAD")")
                                                .font(AppFont.body(12))
                                                .foregroundStyle(t.soft)
                                                .lineLimit(1)
                                                .truncationMode(.tail)
                                            Spacer(minLength: 0)
                                        }
                                        .padding(.trailing, 12)
                                        .frame(height: rowHeight)
                                        .background { AppRowBackground(selected: wipSelected) }
                                        .contentShape(Rectangle())
                                        .onTapGesture { state.selectWip() }
                                    } else if let c = row.commit {
                                        let isSel = state.selectedView == "commit" && state.selectedCommit?.sha == c.sha
                                        let isHead = c.sha == state.status?.headSha
                                        let isHov = hoveredSha == c.sha
                                        let laneCol = t.laneColor(row.colorHex)

                                        HStack(spacing: 6) {
                                            Spacer().frame(width: graphColWidth)

                                            // Ref pills: square, lane-coloured border; HEAD branch filled fg.
                                            ForEach(c.refs.prefix(maxPills)) { r in
                                                AppPill(
                                                    r.name,
                                                    color: r.isHead ? t.fg : laneCol,
                                                    filled: r.isHead,
                                                    icon: refIcon(r.kind),
                                                    maxWidth: pillMaxWidth
                                                )
                                            }

                                            if c.gpgStatus == "G" {
                                                Image(systemName: "checkmark.shield")
                                                    .font(.system(size: 11, weight: .regular))
                                                    .foregroundStyle(t.success)
                                                    .help("Verified signature")
                                            }

                                            Text(c.subject)
                                                .font(AppFont.body(12, weight: isHead ? .semibold : .regular))
                                                .foregroundStyle(t.fg)
                                                .lineLimit(1)
                                                .truncationMode(.tail)
                                                .frame(maxWidth: .infinity, alignment: .leading)

                                            if showAuthor {
                                                Text(c.authorName)
                                                    .font(AppFont.body(11.5))
                                                    .foregroundStyle(t.soft)
                                                    .lineLimit(1)
                                                    .frame(width: 130, alignment: .leading)
                                            }

                                            if showDate {
                                                Text(formatRelativeTime(c.authorTimestamp))
                                                    .font(AppFont.mono(11))
                                                    .foregroundStyle(t.muted)
                                                    .lineLimit(1)
                                                    .frame(width: 72, alignment: .trailing)
                                            }

                                            if showSha {
                                                Text(c.shortSha)
                                                    .font(AppFont.mono(11))
                                                    .foregroundStyle(t.muted)
                                                    .frame(width: 68, alignment: .trailing)
                                                    .onTapGesture {
                                                        NSPasteboard.general.clearContents()
                                                        NSPasteboard.general.setString(c.sha, forType: .string)
                                                        state.toast("info", "Copied SHA \(c.shortSha)")
                                                    }
                                            }
                                        }
                                        .padding(.trailing, 12)
                                        .frame(height: rowHeight)
                                        .background { AppRowBackground(selected: isSel, hovered: isHov) }
                                        .contentShape(Rectangle())
                                        .onHover { inside in hoveredSha = inside ? c.sha : (hoveredSha == c.sha ? nil : hoveredSha) }
                                        .onTapGesture { Task { await state.selectCommit(c) } }
                                        .contextMenu {
                                            Button("Checkout Commit") {
                                                Task {
                                                    await state.runRecordedMutatingAction(label: "Checkout \(c.shortSha)") {
                                                        try await GitService.checkoutTarget(repoPath: state.activeRepoPath!, target: c.sha)
                                                    }
                                                }
                                            }
                                            Button("Create Branch Here...") { state.actionSheet = .branch(startPoint: c.sha) }
                                            Button("Create Tag Here...") { state.actionSheet = .tag(targetSha: c.sha) }
                                            Divider()
                                            Button("Cherry-pick Commit") {
                                                Task {
                                                    await state.runRecordedMutatingAction(label: "Cherry-pick \(c.shortSha)") {
                                                        try await GitService.cherryPickCommit(repoPath: state.activeRepoPath!, sha: c.sha, profile: state.activeProfile)
                                                    }
                                                }
                                            }
                                            Button("Revert Commit") {
                                                Task {
                                                    await state.runRecordedMutatingAction(label: "Revert \(c.shortSha)") {
                                                        try await GitService.revertCommit(repoPath: state.activeRepoPath!, sha: c.sha, profile: state.activeProfile)
                                                    }
                                                }
                                            }
                                            Button("Interactive Rebase from Here") {
                                                Task { await state.openInteractiveRebase(c.sha) }
                                            }
                                            Divider()
                                            Button("Reset → Soft") { runReset(c.sha, mode: "soft") }
                                            Button("Reset → Mixed") { runReset(c.sha, mode: "mixed") }
                                            Button("Reset → Hard", role: .destructive) { runReset(c.sha, mode: "hard") }
                                            Divider()
                                            Button("Copy Commit SHA") {
                                                NSPasteboard.general.clearContents()
                                                NSPasteboard.general.setString(c.sha, forType: .string)
                                                state.toast("info", "Copied \(c.shortSha)")
                                            }
                                        }
                                    }
                                }
                            }

                            // Straight edges + square nodes
                            Canvas { ctx, _ in
                                drawGraph(ctx: ctx, layout: layout, theme: t)
                            }
                            .frame(width: graphColWidth, height: CGFloat(layout.rows.count) * rowHeight)
                            .allowsHitTesting(false)
                        }
                    }
                    .background(t.bg)
                }
            }
        }
    }

    private func refIcon(_ kind: String) -> String? {
        switch kind {
        case "tag": return "tag"
        case "stash": return "archivebox"
        case "remote": return "cloud"
        default: return nil
        }
    }

    /// Edges are straight: a 45° diagonal plus a vertical run. Branching out to a new lane
    /// leaves the node diagonally and then runs down the lane; joining an inner lane runs
    /// down its own lane and turns diagonally into the parent.
    private func drawGraph(ctx: GraphicsContext, layout: GraphLayoutResult, theme t: AppTheme) {
        for row in layout.rows {
            for edge in row.edgesFromHere {
                let x1 = padLeft + CGFloat(edge.fromLane) * laneWidth
                let y1 = CGFloat(edge.fromRow) * rowHeight + rowHeight / 2
                let x2 = padLeft + CGFloat(edge.toLane) * laneWidth
                let y2 = CGFloat(edge.toRow) * rowHeight + rowHeight / 2
                let dx = abs(x2 - x1)
                let dy = max(0, y2 - y1)

                var path = Path()
                path.move(to: CGPoint(x: x1, y: y1))
                if dx < 0.5 {
                    path.addLine(to: CGPoint(x: x2, y: y2))
                } else {
                    let diag = min(dx, dy)
                    if x2 > x1 {
                        path.addLine(to: CGPoint(x: x2, y: y1 + diag))
                        path.addLine(to: CGPoint(x: x2, y: y2))
                    } else {
                        path.addLine(to: CGPoint(x: x1, y: y2 - diag))
                        path.addLine(to: CGPoint(x: x2, y: y2))
                    }
                }
                let style = edge.isDashed
                    ? StrokeStyle(lineWidth: 1.5, lineCap: .butt, lineJoin: .miter, dash: [4, 3])
                    : StrokeStyle(lineWidth: 1.5, lineCap: .butt, lineJoin: .miter)
                ctx.stroke(path, with: .color(t.laneColor(edge.colorHex)), style: style)
            }
        }

        let headSha = state.status?.headSha
        for row in layout.rows {
            let cx = padLeft + CGFloat(row.lane) * laneWidth
            let cy = CGFloat(row.rowIndex) * rowHeight + rowHeight / 2
            let col = t.laneColor(row.colorHex)
            if row.isWip {
                // WIP: dashed square outline
                let p = Path(CGRect(x: cx - 5, y: cy - 5, width: 10, height: 10))
                ctx.fill(p, with: .color(t.bg))
                ctx.stroke(p, with: .color(col), style: StrokeStyle(lineWidth: 1.5, dash: [2.5, 2]))
            } else if let c = row.commit {
                if c.isStash {
                    // Stash: hollow diamond
                    var p = Path()
                    p.move(to: CGPoint(x: cx, y: cy - 5.5))
                    p.addLine(to: CGPoint(x: cx + 5.5, y: cy))
                    p.addLine(to: CGPoint(x: cx, y: cy + 5.5))
                    p.addLine(to: CGPoint(x: cx - 5.5, y: cy))
                    p.closeSubpath()
                    ctx.fill(p, with: .color(t.bg))
                    ctx.stroke(p, with: .color(col), lineWidth: 1.5)
                } else if c.sha == headSha {
                    // HEAD: hollow square with a filled core
                    let outer = Path(CGRect(x: cx - 6, y: cy - 6, width: 12, height: 12))
                    let inner = Path(CGRect(x: cx - 2, y: cy - 2, width: 4, height: 4))
                    ctx.fill(outer, with: .color(t.bg))
                    ctx.stroke(outer, with: .color(col), lineWidth: 2)
                    ctx.fill(inner, with: .color(col))
                } else if c.parents.count > 1 {
                    // Merge: hollow square
                    let p = Path(CGRect(x: cx - 4.5, y: cy - 4.5, width: 9, height: 9))
                    ctx.fill(p, with: .color(t.bg))
                    ctx.stroke(p, with: .color(col), lineWidth: 1.5)
                } else {
                    // Normal: filled square
                    let p = Path(CGRect(x: cx - 4, y: cy - 4, width: 8, height: 8))
                    ctx.fill(p, with: .color(col))
                }
            }
        }
    }

    private func runReset(_ sha: String, mode: String) {
        Task {
            await state.runRecordedMutatingAction(label: "Reset (\(mode))") {
                try await GitService.resetToCommit(repoPath: state.activeRepoPath!, sha: sha, mode: mode)
            }
        }
    }
}

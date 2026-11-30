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
                    Text("GRAPH").frame(width: graphColWidth, alignment: .leading)
                    Text("BRANCH / COMMIT").frame(maxWidth: .infinity, alignment: .leading)
                    if showAuthor { Text("AUTHOR").frame(width: 130, alignment: .leading) }
                    if showDate { Text("DATE").frame(width: 72, alignment: .trailing) }
                    if showSha { Text("SHA").frame(width: 68, alignment: .trailing) }
                }
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(t.textMuted)
                .padding(.horizontal, 12)
                .frame(height: 28)
                .background(t.bgChrome)
                .overlay(alignment: .bottom) { Rectangle().fill(t.borderSubtle).frame(height: 1) }

                if layout.rows.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "point.3.connected.trianglepath.dotted").font(.system(size: 28)).foregroundStyle(t.textMuted)
                        Text("No commits yet in this repository").font(.system(size: 13)).foregroundStyle(t.textMuted)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(t.bgCanvas)
                } else {
                    ScrollView {
                        ZStack(alignment: .topLeading) {
                            // Bezier edges + nodes canvas
                            Canvas { ctx, _ in
                                for row in layout.rows {
                                    for edge in row.edgesFromHere {
                                        let x1 = padLeft + CGFloat(edge.fromLane) * laneWidth
                                        let y1 = CGFloat(edge.fromRow) * rowHeight + rowHeight / 2
                                        let x2 = padLeft + CGFloat(edge.toLane) * laneWidth
                                        let y2 = CGFloat(edge.toRow) * rowHeight + rowHeight / 2
                                        var path = Path()
                                        path.move(to: CGPoint(x: x1, y: y1))
                                        if abs(x1 - x2) < 0.5 {
                                            path.addLine(to: CGPoint(x: x2, y: y2))
                                        } else {
                                            let midY = (y1 + y2) / 2
                                            path.addCurve(to: CGPoint(x: x2, y: y2), control1: CGPoint(x: x1, y: midY), control2: CGPoint(x: x2, y: midY))
                                        }
                                        let style = edge.isDashed
                                            ? StrokeStyle(lineWidth: 2, lineCap: .round, dash: [4, 3])
                                            : StrokeStyle(lineWidth: 2, lineCap: .round)
                                        ctx.stroke(path, with: .color(Color(hex: edge.colorHex)), style: style)
                                    }
                                }

                                for row in layout.rows {
                                    let cx = padLeft + CGFloat(row.lane) * laneWidth
                                    let cy = CGFloat(row.rowIndex) * rowHeight + rowHeight / 2
                                    let col = Color(hex: row.colorHex)
                                    if row.isWip {
                                        let p = Path(ellipseIn: CGRect(x: cx - 5, y: cy - 5, width: 10, height: 10))
                                        ctx.fill(p, with: .color(t.bgCanvas))
                                        ctx.stroke(p, with: .color(col), style: StrokeStyle(lineWidth: 2, dash: [2.5, 2]))
                                    } else if let c = row.commit {
                                        if c.isStash {
                                            let p = Path(roundedRect: CGRect(x: cx - 4.5, y: cy - 4.5, width: 9, height: 9), cornerRadius: 2)
                                            ctx.fill(p, with: .color(t.bgCanvas))
                                            ctx.stroke(p, with: .color(col), lineWidth: 2)
                                        } else if c.sha == state.status?.headSha {
                                            let outer = Path(ellipseIn: CGRect(x: cx - 6, y: cy - 6, width: 12, height: 12))
                                            let inner = Path(ellipseIn: CGRect(x: cx - 2.2, y: cy - 2.2, width: 4.4, height: 4.4))
                                            ctx.fill(outer, with: .color(t.bgCanvas))
                                            ctx.stroke(outer, with: .color(col), lineWidth: 2.5)
                                            ctx.fill(inner, with: .color(col))
                                        } else if c.parents.count > 1 {
                                            let p = Path(ellipseIn: CGRect(x: cx - 5, y: cy - 5, width: 10, height: 10))
                                            ctx.fill(p, with: .color(t.bgCanvas))
                                            ctx.stroke(p, with: .color(col), lineWidth: 2)
                                        } else {
                                            let p = Path(ellipseIn: CGRect(x: cx - 4.2, y: cy - 4.2, width: 8.4, height: 8.4))
                                            ctx.fill(p, with: .color(col))
                                        }
                                    }
                                }
                            }
                            .frame(width: graphColWidth, height: CGFloat(layout.rows.count) * rowHeight)
                            .allowsHitTesting(false)

                            // Row contents
                            LazyVStack(spacing: 0) {
                                ForEach(layout.rows) { row in
                                    if row.isWip {
                                        HStack(spacing: 8) {
                                            Spacer().frame(width: graphColWidth)
                                            Text("// WIP")
                                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                                .padding(.horizontal, 6).padding(.vertical, 1)
                                                .background(t.accentAmber.opacity(0.18))
                                                .foregroundStyle(t.accentAmber)
                                                .clipShape(RoundedRectangle(cornerRadius: 4))
                                            Text("\((state.status?.dirtyCount ?? 0)) uncommitted change(s) on \(state.status?.headBranch ?? "HEAD")")
                                                .font(.system(size: 12))
                                                .italic()
                                                .foregroundStyle(t.textSecondary)
                                                .lineLimit(1)
                                                .truncationMode(.tail)
                                            Spacer(minLength: 0)
                                        }
                                        .padding(.trailing, 12)
                                        .frame(height: rowHeight)
                                        .background(state.selectedView == "wip" ? t.accentTeal.opacity(0.14) : .clear)
                                        .contentShape(Rectangle())
                                        .onTapGesture { state.selectWip() }
                                    } else if let c = row.commit {
                                        let isSel = state.selectedView == "commit" && state.selectedCommit?.sha == c.sha
                                        let isHead = c.sha == state.status?.headSha
                                        let isHov = hoveredSha == c.sha

                                        HStack(spacing: 6) {
                                            Spacer().frame(width: graphColWidth)

                                            // Ref pills
                                            ForEach(c.refs.prefix(maxPills)) { r in
                                                let pillCol: Color = r.kind == "tag" ? t.accentAmber : (r.kind == "stash" ? t.accentPurple : (r.kind == "remote" ? t.accentBlue : Color(hex: row.colorHex)))
                                                HStack(spacing: 3) {
                                                    Image(systemName: r.kind == "tag" ? "tag.fill" : (r.kind == "stash" ? "archivebox.fill" : (r.kind == "remote" ? "cloud" : "laptopcomputer")))
                                                        .font(.system(size: 9))
                                                    Text(r.name)
                                                        .font(.system(size: 10.5, weight: .medium))
                                                        .lineLimit(1)
                                                        .truncationMode(.tail)
                                                }
                                                .frame(maxWidth: pillMaxWidth, alignment: .leading)
                                                .fixedSize(horizontal: true, vertical: false)
                                                .padding(.horizontal, 5).padding(.vertical, 1)
                                                .background(r.isHead ? pillCol : t.bgElevated)
                                                .foregroundStyle(r.isHead ? Color.black : t.textPrimary)
                                                .overlay(RoundedRectangle(cornerRadius: 4).stroke(pillCol, lineWidth: 1))
                                                .clipShape(RoundedRectangle(cornerRadius: 4))
                                            }

                                            if c.gpgStatus == "G" {
                                                Image(systemName: "checkmark.shield.fill")
                                                    .font(.system(size: 11))
                                                    .foregroundStyle(t.accentGreen)
                                            }

                                            Text(c.subject)
                                                .font(.system(size: 12, weight: isHead ? .semibold : .regular))
                                                .lineLimit(1)
                                                .truncationMode(.tail)
                                                .frame(maxWidth: .infinity, alignment: .leading)

                                            if showAuthor {
                                                Text(c.authorName)
                                                    .font(.system(size: 11.5))
                                                    .foregroundStyle(t.textSecondary)
                                                    .lineLimit(1)
                                                    .frame(width: 130, alignment: .leading)
                                            }

                                            if showDate {
                                                Text(formatRelativeTime(c.authorTimestamp))
                                                    .font(.system(size: 11))
                                                    .foregroundStyle(t.textMuted)
                                                    .frame(width: 72, alignment: .trailing)
                                            }

                                            if showSha {
                                                Text(c.shortSha)
                                                    .font(.system(size: 11, design: .monospaced))
                                                    .foregroundStyle(t.textMuted)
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
                                        .background(isSel ? t.bgActive : (isHov ? t.bgHover.opacity(0.6) : .clear))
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
                        }
                    }
                    .background(t.bgCanvas)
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

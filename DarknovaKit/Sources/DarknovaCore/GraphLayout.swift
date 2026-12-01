import Foundation

/// Commit graph lane colours: eight muted hues, the same in both themes.
/// Index 0 is the main line; the UI draws it in the theme's foreground colour.
public let graphPaletteHex: [String] = [
    "#e6e6e6", // Main line (foreground)
    "#7aa2f7", // Blue
    "#bb9af7", // Violet
    "#9ece6a", // Green
    "#e0af68", // Amber
    "#f7768e", // Rose
    "#7dcfff", // Cyan
    "#c0caf5", // Periwinkle
]

public struct GraphEdge: Hashable, Sendable {
    public let fromRow: Int
    public let fromLane: Int
    public let toRow: Int
    public let toLane: Int
    public let colorHex: String
    public let isDashed: Bool

    public init(fromRow: Int, fromLane: Int, toRow: Int, toLane: Int, colorHex: String, isDashed: Bool = false) {
        self.fromRow = fromRow
        self.fromLane = fromLane
        self.toRow = toRow
        self.toLane = toLane
        self.colorHex = colorHex
        self.isDashed = isDashed
    }
}

public struct GraphRow: Identifiable, Hashable, Sendable {
    public var id: String { isWip ? "wip-row" : (commit?.sha ?? "row-\(rowIndex)") }
    public let rowIndex: Int
    public let isWip: Bool
    public let commit: CommitInfo?
    public var lane: Int
    public var colorHex: String
    public let activeLaneColors: [String?]
    public var edgesFromHere: [GraphEdge]
}

public struct GraphLayoutResult: Sendable {
    public let rows: [GraphRow]
    public let maxLanes: Int
}

private struct LaneSlot {
    var expectedSha: String
    var colorIndex: Int
}

public func computeCommitGraphLayout(
    commits: [CommitInfo],
    hasWip: Bool = false,
    headSha: String? = nil
) -> GraphLayoutResult {
    var rows: [GraphRow] = []
    var slots: [LaneSlot?] = []
    var nextColorIdx = 0
    var maxLanes = 1

    func allocColor() -> Int {
        let idx = nextColorIdx % graphPaletteHex.count
        nextColorIdx += 1
        return idx
    }

    func findEmptyLane() -> Int {
        if let free = slots.firstIndex(where: { $0 == nil }) {
            return free
        }
        slots.append(nil)
        return slots.count - 1
    }

    let rowOffset = (hasWip && !commits.isEmpty) ? 1 : 0
    var shaToRow: [String: Int] = [:]
    for (idx, c) in commits.enumerated() {
        shaToRow[c.sha] = idx + rowOffset
    }

    if hasWip && !commits.isEmpty {
        let headRow = headSha.flatMap { shaToRow[$0] } ?? 1
        let wipColor = graphPaletteHex[0]
        rows.append(
            GraphRow(
                rowIndex: 0,
                isWip: true,
                commit: nil,
                lane: 0,
                colorHex: wipColor,
                activeLaneColors: [wipColor],
                edgesFromHere: [
                    GraphEdge(fromRow: 0, fromLane: 0, toRow: headRow, toLane: 0, colorHex: wipColor, isDashed: true)
                ]
            )
        )
    }

    for (i, commit) in commits.enumerated() {
        let rowIndex = i + rowOffset

        var matchingLanes: [Int] = []
        for l in 0..<slots.count where slots[l]?.expectedSha == commit.sha {
            matchingLanes.append(l)
        }

        let lane: Int
        let colorIndex: Int
        if let first = matchingLanes.first, let slot = slots[first] {
            lane = first
            colorIndex = slot.colorIndex
            for m in matchingLanes.dropFirst() {
                slots[m] = nil
            }
        } else {
            lane = findEmptyLane()
            colorIndex = allocColor()
        }

        let nodeColor = graphPaletteHex[colorIndex % graphPaletteHex.count]
        var activeLaneColors: [String?] = slots.map { slot in
            guard let s = slot else { return nil }
            return graphPaletteHex[s.colorIndex % graphPaletteHex.count]
        }
        while activeLaneColors.count <= lane {
            activeLaneColors.append(nil)
        }
        activeLaneColors[lane] = nodeColor

        var edgesFromHere: [GraphEdge] = []
        if commit.parents.isEmpty {
            slots[lane] = nil
        } else {
            let firstParent = commit.parents[0]
            let existingFirstLane = slots.enumerated().first(where: { $0.offset != lane && $0.element?.expectedSha == firstParent })?.offset

            if let existingLane = existingFirstLane {
                slots[lane] = nil
                if let targetRow = shaToRow[firstParent] {
                    edgesFromHere.append(
                        GraphEdge(fromRow: rowIndex, fromLane: lane, toRow: targetRow, toLane: existingLane, colorHex: nodeColor, isDashed: commit.isStash)
                    )
                }
            } else {
                slots[lane] = LaneSlot(expectedSha: firstParent, colorIndex: colorIndex)
                if let targetRow = shaToRow[firstParent] {
                    edgesFromHere.append(
                        GraphEdge(fromRow: rowIndex, fromLane: lane, toRow: targetRow, toLane: lane, colorHex: nodeColor, isDashed: commit.isStash)
                    )
                }
            }

            for parentSha in commit.parents.dropFirst() {
                let parentLane: Int
                let parentColorIdx: Int
                if let existingIdx = slots.firstIndex(where: { $0?.expectedSha == parentSha }), let existingSlot = slots[existingIdx] {
                    parentLane = existingIdx
                    parentColorIdx = existingSlot.colorIndex
                } else {
                    parentLane = findEmptyLane()
                    parentColorIdx = allocColor()
                    slots[parentLane] = LaneSlot(expectedSha: parentSha, colorIndex: parentColorIdx)
                }
                let edgeColor = graphPaletteHex[parentColorIdx % graphPaletteHex.count]
                if let targetRow = shaToRow[parentSha] {
                    edgesFromHere.append(
                        GraphEdge(fromRow: rowIndex, fromLane: lane, toRow: targetRow, toLane: parentLane, colorHex: edgeColor)
                    )
                }
            }
        }

        while let last = slots.last, last == nil {
            slots.removeLast()
        }

        maxLanes = max(maxLanes, activeLaneColors.count, slots.count, lane + 1)
        rows.append(
            GraphRow(
                rowIndex: rowIndex,
                isWip: false,
                commit: commit,
                lane: lane,
                colorHex: nodeColor,
                activeLaneColors: activeLaneColors,
                edgesFromHere: edgesFromHere
            )
        )
    }

    if hasWip && !commits.isEmpty && rows.count > 1 {
        let headRowObj = headSha.flatMap { target in
            rows.first(where: { !$0.isWip && $0.commit?.sha == target })
        } ?? rows[1]
        rows[0].lane = headRowObj.lane
        rows[0].colorHex = headRowObj.colorHex
        rows[0].edgesFromHere = [
            GraphEdge(fromRow: 0, fromLane: headRowObj.lane, toRow: headRowObj.rowIndex, toLane: headRowObj.lane, colorHex: headRowObj.colorHex, isDashed: true)
        ]
    }

    return GraphLayoutResult(rows: rows, maxLanes: maxLanes)
}

public func formatRelativeTime(_ unixSeconds: Int64) -> String {
    guard unixSeconds > 0 else { return "" }
    let now = Int64(Date().timeIntervalSince1970)
    let diff = max(0, now - unixSeconds)
    if diff < 60 { return "just now" }
    if diff < 3600 { return "\(diff / 60)m ago" }
    if diff < 86400 { return "\(diff / 3600)h ago" }
    if diff < 2_592_000 { return "\(diff / 86400)d ago" }
    if diff < 31_536_000 { return "\(diff / 2_592_000)mo ago" }
    return "\(diff / 31_536_000)y ago"
}

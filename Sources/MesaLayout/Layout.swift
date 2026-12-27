/// Coordinates use logical points, with the origin at the top left of the primary display.
public struct Frame: Equatable, Codable, Sendable {
    public let x: Int
    public let y: Int
    public let width: Int
    public let height: Int

    public init(x: Int = 0, y: Int = 0, width: Int, height: Int) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    // Keep coordinate math bounded even with untrusted input from a JSON file.
    var valid: Bool {
        (-1_000_000...1_000_000).contains(x) && (-1_000_000...1_000_000).contains(y)
            && (1...1_000_000).contains(width) && (1...1_000_000).contains(height)
            && x + width <= 1_000_000 && y + height <= 1_000_000
    }
}

public enum LayoutError: Error, Equatable, Sendable, CustomStringConvertible {
    case invalidFrame
    case invalidTiles
    case invalidSpacing
    case insufficientSpace(required: Int, available: Int)
    case invalidMeasurement

    public var description: String {
        switch self {
        case .invalidFrame:
            "Use a positive size and coordinates within one million points of the origin."
        case .invalidTiles:
            "Use 1–8 tiles. Each needs a weight of 1–100 and a minimum of 0–1,000,000."
        case .invalidSpacing:
            "Gap and inset must be 0–4096 points. Leave room inside the shorter dimension."
        case .insufficientSpace(let required, let available):
            "The layout needs at least \(required) points. The display offers \(available)."
        case .invalidMeasurement:
            "Supply one valid frame per tile."
        }
    }
}

/// A tile's minimum is its width in columns mode or its height in rows mode.
public struct Tile: Equatable, Codable, Sendable {
    public let weight: Int
    public let minimum: Int

    public init(weight: Int = 1, minimum: Int = 0) {
        self.weight = weight
        self.minimum = minimum
    }
}

public enum Axis: String, Codable, Sendable {
    case columns
    case rows

    func length(_ frame: Frame) -> Int {
        self == .columns ? frame.width : frame.height
    }
}

/// A pure, deterministic, integer layout. Both the CLI and the native app use this code.
public struct Layout: Equatable, Codable, Sendable {
    public let area: Frame
    public let axis: Axis
    public let gap: Int
    public let inset: Int
    public let tiles: [Tile]

    public init(
        area: Frame,
        axis: Axis = .columns,
        gap: Int = 0,
        inset: Int = 0,
        tiles: [Tile] = [Tile(), Tile(), Tile()]
    ) {
        self.area = area
        self.axis = axis
        self.gap = gap
        self.inset = inset
        self.tiles = tiles
    }

    /// Divide the full area, preserving configured gaps, edge insets and all minimums.
    /// No partial plan is returned when the constraints are impossible.
    public func frames() throws -> [Frame] {
        guard area.valid else { throw LayoutError.invalidFrame }
        guard (1...8).contains(tiles.count),
            tiles.allSatisfy({ (1...100).contains($0.weight) && (0...1_000_000).contains($0.minimum) })
        else { throw LayoutError.invalidTiles }
        guard (0...4096).contains(gap), (0...4096).contains(inset),
            (axis == .columns ? area.height : area.width) > 2 * inset
        else { throw LayoutError.invalidSpacing }

        let reserved = 2 * inset + (tiles.count - 1) * gap
        let full = axis.length(area)
        let required = tiles.reduce(reserved) { $0 + max($1.minimum, 1) }
        guard required <= full else {
            throw LayoutError.insufficientSpace(required: required, available: full)
        }

        var offset = inset
        return lengths(full - reserved).map { span in
            defer { offset += span + gap }
            switch axis {
            case .columns:
                return Frame(
                    x: area.x + offset, y: area.y + inset, width: span,
                    height: area.height - 2 * inset)
            case .rows:
                return Frame(
                    x: area.x + inset, y: area.y + offset,
                    width: area.width - 2 * inset, height: span)
            }
        }
    }

    private func lengths(_ usable: Int) -> [Int] {
        var free = usable
        var open = Array(tiles.indices)
        var result = Array(repeating: 0, count: tiles.count)
        // Freeze tiles whose minimum exceeds their proportional share. Recompute the
        // remaining proportions until every free tile can respect its minimum.
        while !open.isEmpty {
            let total = open.reduce(0) { $0 + tiles[$1].weight }
            if let fixed = open.first(where: { max(tiles[$0].minimum, 1) * total > free * tiles[$0].weight })
            {
                result[fixed] = max(tiles[fixed].minimum, 1)
                free -= result[fixed]
                open.removeAll { $0 == fixed }
                continue
            }
            // Largest remainders win spare points. Source order breaks ties.
            for index in open {
                result[index] = (free * tiles[index].weight) / total
            }
            let spare = free - open.reduce(0) { $0 + result[$1] }
            let ranked = open.sorted { lhs, rhs in
                let l = free * tiles[lhs].weight % total
                let r = free * tiles[rhs].weight % total
                return l == r ? lhs < rhs : l > r
            }
            for index in ranked.prefix(spare) { result[index] += 1 }
            break
        }
        return result
    }

    /// Learn constraints from windows that refused to shrink along the split axis.
    public func adapting(to measured: [Frame]) throws -> Layout {
        let target = try frames()
        guard measured.count == target.count, measured.allSatisfy(\.valid) else {
            throw LayoutError.invalidMeasurement
        }
        let updated = tiles.indices.map { index in
            let observed = axis.length(measured[index])
            guard observed > axis.length(target[index]) else { return tiles[index] }
            return Tile(weight: tiles[index].weight, minimum: max(tiles[index].minimum, observed))
        }
        return Layout(area: area, axis: axis, gap: gap, inset: inset, tiles: updated)
    }

    /// Allow a small amount of app-specific rounding, never overlap or off-screen clipping.
    public func fits(_ measured: [Frame]) -> Bool {
        guard let target = try? frames(), measured.count == tiles.count,
            measured.allSatisfy(\.valid)
        else { return false }
        for (index, frame) in measured.enumerated() {
            let goal = target[index]
            guard frame.x >= area.x, frame.y >= area.y,
                frame.x + frame.width <= area.x + area.width,
                frame.y + frame.height <= area.y + area.height,
                abs(frame.x - goal.x) <= 2, abs(frame.y - goal.y) <= 2,
                abs(frame.x + frame.width - goal.x - goal.width) <= 2,
                abs(frame.y + frame.height - goal.y - goal.height) <= 2,
                axis.length(frame) >= tiles[index].minimum
            else { return false }
            if index > 0 {
                let previous = measured[index - 1]
                switch axis {
                case .columns:
                    guard previous.x + previous.width <= frame.x else { return false }
                case .rows:
                    guard previous.y + previous.height <= frame.y else { return false }
                }
            }
        }
        return true
    }
}

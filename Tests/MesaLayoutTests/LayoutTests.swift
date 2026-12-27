import Foundation
import MesaLayout

struct CheckFailure: Error, CustomStringConvertible {
    let description: String
}

func check(
    _ condition: @autoclosure () throws -> Bool,
    _ context: @autoclosure () -> String = "Unexpected result",
    file: StaticString = #fileID, line: UInt = #line
) throws {
    guard try condition() else { throw CheckFailure(description: "\(file):\(line)   \(context())") }
}

private func reject(_ layout: Layout, _ expected: LayoutError) throws {
    do {
        _ = try layout.frames()
        throw CheckFailure(description: "Invalid layout accepted")
    } catch let error as LayoutError {
        try check(error == expected)
    }
}

func knownLayouts() throws {
    // Keep the opposite edge fixed, so a stricter check there cannot mask a regression.
    let box = Layout(area: Frame(width: 100, height: 100), tiles: [Tile()])
    for delta in [2, 3] {
        let span = 100 - delta
        for measured in [
            Frame(x: delta, width: span, height: 100), Frame(width: span, height: 100),
            Frame(y: delta, width: 100, height: span), Frame(width: 100, height: span),
        ] {
            try check(box.fits([measured]) == (delta == 2), "Unexpected edge tolerance for \(measured)")
        }
    }
    let area = Frame(x: -1920, y: -1010, width: 1920, height: 1010)
    let layout = Layout(area: area)
    let actual = try layout.frames()
    try check(actual.map(\.x) == [-1920, -1280, -640])
    try check(actual.map(\.width) == [640, 640, 640])
    try check(layout.fits(actual))
    try check(!layout.fits([]))
    try check(!layout.fits([actual[0], actual[0], actual[2]]))
    let fixed = Layout(area: area, tiles: [Tile(minimum: 730), Tile(), Tile()])
    try check(try fixed.frames().map(\.width) == [730, 595, 595])
    let learned = try layout.adapting(to: [Frame(width: 730, height: 1010), actual[1], actual[2]])
    try check(learned == fixed)
    let cascade = Layout(
        area: Frame(width: 1300, height: 900),
        tiles: [Tile(minimum: 700), Tile(minimum: 400), Tile()])
    try check(try cascade.frames().map(\.width) == [700, 400, 200])
    let wide = Layout(
        area: Frame(width: 1920, height: 1040), gap: 16, inset: 20,
        tiles: [Tile(minimum: 520), Tile(weight: 2, minimum: 660), Tile(minimum: 390)])
    try check(try wide.frames().map(\.width) == [520, 885, 443])
    let portrait = Layout(
        area: Frame(y: -1920, width: 1080, height: 1920), axis: .rows, gap: 10, inset: 10,
        tiles: [Tile(weight: 2, minimum: 440), Tile(minimum: 300), Tile(minimum: 500)])
    let rows = try portrait.frames()
    try check(rows.map(\.height) == [920, 460, 500])
    try check(rows.map(\.y) == [-1910, -980, -510])
    try check(portrait.fits(rows))
    try check(!portrait.fits([rows[0], rows[1], rows[1]]))
    let remainder = Layout(area: Frame(width: 101, height: 600))
    try check(try remainder.frames().map(\.width) == [34, 34, 33])
    let tiny = Layout(area: Frame(width: 3, height: 1), tiles: [Tile(weight: 100), Tile(), Tile()])
    try check(try tiny.frames().map(\.width) == [1, 1, 1])
    let single = Layout(area: Frame(x: 0, y: 1, width: 500, height: 500), inset: 5, tiles: [Tile()])
    try check(try single.frames() == [Frame(x: 5, y: 6, width: 490, height: 490)])
    let roundtrip = try JSONDecoder().decode(Layout.self, from: JSONEncoder().encode(portrait))
    try check(roundtrip == portrait)
}

func malformedInput() throws {
    let area = Frame(width: 800, height: 600)
    for frame in [
        Frame(x: .min, width: 1, height: 1), Frame(y: .max, width: 1, height: 1),
        Frame(width: 0, height: 1), Frame(width: .max, height: .max),
        Frame(width: 1, height: .min), Frame(x: 999_990, width: 1_000, height: 1),
    ] {
        try reject(Layout(area: frame), .invalidFrame)
    }
    for tile in [Tile(weight: 0), Tile(weight: .max), Tile(minimum: -1), Tile(minimum: .max)] {
        try reject(Layout(area: area, tiles: [tile]), .invalidTiles)
    }
    try reject(Layout(area: area, tiles: []), .invalidTiles)
    try reject(Layout(area: area, tiles: Array(repeating: Tile(), count: 9)), .invalidTiles)
    try reject(Layout(area: area, gap: .max), .invalidSpacing)
    try reject(Layout(area: area, inset: 300), .invalidSpacing)
    try reject(Layout(area: area, gap: -1), .invalidSpacing)
    let impossible = Layout(area: area, gap: 8, tiles: [Tile(minimum: 400), Tile(minimum: 400)])
    try reject(impossible, .insufficientSpace(required: 808, available: 800))
    try check(!impossible.fits([]))
    let layout = Layout(area: area)
    for sample in [[], [area, area, Frame(width: .max, height: 10)]] {
        try check(!layout.fits(sample))
        do {
            _ = try layout.adapting(to: sample)
            throw CheckFailure(description: "Invalid measurement accepted")
        } catch LayoutError.invalidMeasurement {}
    }
    let offScreen = [
        Frame(x: -1, width: 268, height: 600), Frame(x: 267, width: 267, height: 600),
        Frame(x: 534, width: 266, height: 600),
    ]
    try check(!layout.fits(offScreen))
    let overlap = [Frame(width: 268, height: 600), offScreen[1], offScreen[2]]
    try check(!layout.fits(overlap))
}

func selectionRules() throws {
    let ids: [UInt32] = [13, 51, 10]
    try check(ScreenChoice.automatic.index(in: ids, pointer: nil) == 1)
    try check(ScreenChoice.automatic.index(in: [13], pointer: nil) == 0)
    try check(ScreenChoice.automatic.index(in: [], pointer: 13) == nil)
    try check(ScreenChoice.primary.index(in: ids, pointer: 10) == 0)
    try check(ScreenChoice.pinned(13).index(in: [10], pointer: nil) == nil)
    try check(ScreenChoice.pinned(51).index(in: ids, pointer: 13) == 1)
    try check(ScreenChoice.pointer.index(in: ids, pointer: 10) == 2)
    try check(ScreenChoice.pointer.index(in: ids, pointer: nil) == nil)
    let focused = WindowPreference(
        main: true, focused: true, onTarget: false, concealed: false, standard: true)
    let displayed = WindowPreference(
        main: false, focused: false, onTarget: true, concealed: false, standard: true)
    let minimized = WindowPreference(
        main: true, focused: true, onTarget: true, concealed: true, standard: true)
    try check(focused.score(includeConcealed: false) > displayed.score(includeConcealed: false))
    try check(minimized.score(includeConcealed: false) == -1)
    try check(minimized.score(includeConcealed: true) < displayed.score(includeConcealed: true))
}

// Fixed seed for reproducibility. Test both orientations for every set of constraints.
func generatedLayouts() throws {
    var seed: UInt64 = 123_456_789
    func sample(_ bound: Int) -> Int {
        seed = 6_364_136_223_846_793_005 &* seed &+ 1_442_695_040_888_963_407
        return Int((seed >> 10) % UInt64(bound))
    }
    for count in 1...8 {
        for attempt in 0..<4000 {
            let tiles = (0..<count).map { _ in Tile(weight: 1 + sample(100), minimum: sample(600)) }
            let length = 1 + sample(4820)
            let gap = sample(33)
            let inset = sample(48)
            let origin = sample(10_000) - 5_000
            let required = 2 * inset + (count - 1) * gap + tiles.reduce(0) { $0 + max($1.minimum, 1) }
            let message = "Seed step \(attempt), count \(count), length \(length), gap \(gap), inset \(inset)"
            let horizontal = Layout(
                area: Frame(x: origin, y: -1324, width: length, height: 1324),
                gap: gap, inset: inset, tiles: tiles)
            let vertical = Layout(
                area: Frame(x: -1324, y: origin, width: 1324, height: length), axis: .rows,
                gap: gap, inset: inset, tiles: tiles)
            if required > length {
                let reason = LayoutError.insufficientSpace(required: required, available: length)
                try reject(horizontal, reason)
                try reject(vertical, reason)
                continue
            }
            let cols = try horizontal.frames()
            let rows = try vertical.frames()
            try check(horizontal.fits(cols) && vertical.fits(rows), message)
            try check(cols.count == count && rows.count == count, message)
            try check(try horizontal.frames() == cols, message)
            var cursor = origin + inset
            for i in tiles.indices {
                let col = cols[i]
                try check(col.width >= max(tiles[i].minimum, 1), message)
                try check(
                    col.x == cursor && col.y == -1324 + inset && col.height == 1324 - 2 * inset, message)
                try check(rows[i] == Frame(x: col.y, y: col.x, width: col.height, height: col.width), message)
                cursor += col.width + gap
            }
            try check(cursor - gap == origin + length - inset, message)
        }
    }
}

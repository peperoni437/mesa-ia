import Foundation
import MesaLayout

let usage = """
    Usage: mesa-plan [--svg] [layout.json | -]
    Calculate window frames in JSON or draw an SVG preview. Use - for stdin.
    Without an input, try a three-column desk. No windows move.
    """

enum InputError: Error, CustomStringConvertible {
    case usageError, inputTooLarge, cannotRead, invalidJSON
    var description: String {
        switch self {
        case .usageError: usage
        case .inputTooLarge: "Input must fit in 64 KiB."
        case .cannotRead: "Could not read the layout file."
        case .invalidJSON: "Invalid layout JSON. Compare keys and types with Examples/desk.json."
        }
    }
}

func readLayout(_ file: String?) throws -> Layout {
    guard let file else {
        return Layout(
            area: Frame(x: -1920, y: 24, width: 1920, height: 1040),
            gap: 16, inset: 20,
            tiles: [Tile(minimum: 520), Tile(weight: 2, minimum: 660), Tile(minimum: 390)])
    }
    let handle: FileHandle
    if file == "-" {
        handle = .standardInput
    } else if let opened = FileHandle(forReadingAtPath: file) {
        handle = opened
    } else {
        throw InputError.cannotRead
    }
    defer { if file != "-" { try? handle.close() } }
    let limit = 64 * 1024
    var data = Data()
    while let chunk = try handle.read(upToCount: limit + 1 - data.count), !chunk.isEmpty {
        data.append(chunk)
        guard data.count <= limit else { throw InputError.inputTooLarge }
    }
    guard let layout = try? JSONDecoder().decode(Layout.self, from: data) else {
        throw InputError.invalidJSON
    }
    return layout
}

do {
    var args = Array(CommandLine.arguments.dropFirst())
    if args == ["--help"] || args == ["-h"] {
        print(usage)
        exit(0)
    }
    let render = args.first == "--svg"
    if render { args.removeFirst() }
    guard args.count <= 1, args.first == "-" || args.first?.hasPrefix("-") != true else {
        throw InputError.usageError
    }
    let layout = try readLayout(args.first)
    let frames = try layout.frames()
    if render {
        print(preview(layout: layout, frames: frames))
    } else {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        print(String(decoding: try encoder.encode(frames), as: UTF8.self))
    }
} catch {
    FileHandle.standardError.write(Data("mesa-plan: \(error)\n".utf8))
    exit(2)
}

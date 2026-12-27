/// An adapter owns a snapshot of one window before an arrangement.
/// Prepare and restore handle hidden or minimized state where applicable.
@MainActor
public protocol WindowHandle: AnyObject {
    func prepare() throws
    func place(_ frame: Frame) throws
    func measure() throws -> Frame
    func raise() throws
    func isVisible() -> Bool
    func restore() throws
    func isRestored() -> Bool
}

public enum ArrangementError: Error, Equatable, Sendable {
    case wrongWindows
    case displayChanged
    case cannotFit
    case notVisible
}

/// Thrown after a best-effort rollback. Indices are zero-based and refer to the original order.
public struct ArrangementFailure: Error {
    public let reason: any Error
    public let unrestored: [Int]
}

/// A committed layout with its in-memory snapshots. Keep the latest one for an Undo action.
@MainActor
public struct Arrangement {
    public let frames: [Frame]
    private let windows: [any WindowHandle]

    /// Tries every window even if an earlier restore failed. Returns any unverified indices.
    public func undo() async -> [Int] {
        await Self.restore(windows)
    }

    private static func restore(_ windows: [any WindowHandle]) async -> [Int] {
        guard !windows.isEmpty else { return [] }
        var failed: Set<Int> = []
        for i in windows.indices.reversed() {
            do {
                try windows[i].restore()
            } catch {
                failed.insert(i)
            }
        }
        // A cancelled placement must still allow the system to finish its rollback.
        await Task { try? await Task.sleep(for: .milliseconds(260)) }.value
        return windows.indices.filter { failed.contains($0) || !windows[$0].isRestored() }
    }

    /// The caller validates the selected screen and window identities before arranging.
    /// No new attempt is made after an error from a native adapter.
    public static func apply(
        _ layout: Layout, to windows: [any WindowHandle],
        displayIsCurrent: @MainActor () -> Bool,
        settle: @MainActor () async throws -> Void = { try await Task.sleep(for: .milliseconds(260)) }
    ) async throws -> Arrangement {
        _ = try layout.frames()
        guard windows.count == layout.tiles.count,
            Set(windows.map { ObjectIdentifier($0) }).count == windows.count
        else { throw ArrangementError.wrongWindows }

        func validate() throws {
            try Task.checkCancellation()
            guard displayIsCurrent() else { throw ArrangementError.displayChanged }
        }

        var touched: [any WindowHandle] = []
        do {
            for window in windows {
                try validate()
                touched.append(window)
                try window.prepare()
            }
            try await settle()
            var plan = layout
            // Apps can enforce a minimum size only after being resized. Permit one
            // extra pass for delayed measurements and one learned bound per tile.
            for _ in 0..<(windows.count + 2) {
                try validate()
                let target = try plan.frames()
                for (window, frame) in zip(windows, target) {
                    try validate()
                    try window.place(frame)
                }
                try await settle()
                try validate()
                let measured = try windows.map { try $0.measure() }
                if !plan.fits(measured) {
                    plan = try plan.adapting(to: measured)
                    continue
                }
                for window in windows.reversed() {
                    try validate()
                    try window.raise()
                }
                try await settle()
                try validate()
                let final = try windows.map { try $0.measure() }
                guard windows.allSatisfy({ $0.isVisible() }) else { throw ArrangementError.notVisible }
                guard plan.fits(final) else { throw ArrangementError.cannotFit }
                try validate()
                return Arrangement(frames: final, windows: windows)
            }
            throw ArrangementError.cannotFit
        } catch {
            let unrestored = await restore(touched)
            throw ArrangementFailure(reason: error, unrestored: unrestored)
        }
    }
}

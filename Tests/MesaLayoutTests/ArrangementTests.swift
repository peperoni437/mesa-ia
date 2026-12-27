import MesaLayout

private enum FakeError: Error, Equatable { case prepare, move, read, raise, restore }

@MainActor
private final class FakeWindow: WindowHandle {
    private let original = Frame(x: 20, y: 15, width: 540, height: 480)
    var frame = Frame(x: 20, y: 15, width: 540, height: 480)
    var floorWidth = 0
    var frozen = false
    var hidden = false
    var failure: FakeError?
    var attempts = 0
    var restores = 0
    var changeAfterRaise = false

    func prepare() throws {
        if failure == .prepare { throw FakeError.prepare }
    }
    func place(_ requested: Frame) throws {
        attempts += 1
        if failure == .move { throw FakeError.move }
        if !frozen {
            frame = Frame(
                x: requested.x, y: requested.y, width: max(floorWidth, requested.width),
                height: requested.height)
        }
    }
    func measure() throws -> Frame {
        if failure == .read { throw FakeError.read }
        return frame
    }
    func raise() throws {
        if failure == .raise { throw FakeError.raise }
        if changeAfterRaise { frame = original }
    }
    func isVisible() -> Bool { !hidden }
    func restore() throws {
        restores += 1
        if failure == .restore { throw FakeError.restore }
        frame = original
    }
    func isRestored() -> Bool { frame == original }
}

@MainActor
func arrangementChecks() async throws {
    func fresh() -> [FakeWindow] { (0..<3).map { _ in FakeWindow() } }
    let layout = Layout(area: Frame(width: 1920, height: 1040))
    let successful = fresh()
    successful[0].floorWidth = 730
    let snapshot = try await Arrangement.apply(layout, to: successful, displayIsCurrent: { true }, settle: {})
    try check(snapshot.frames.map(\.width) == [730, 595, 595])
    try check(successful.allSatisfy { $0.attempts == 2 && $0.restores == 0 })
    let manual = await snapshot.undo()
    try check(manual.isEmpty && successful.allSatisfy { $0.isRestored() })
    let duplicate = fresh()
    do {
        _ = try await Arrangement.apply(
            layout, to: [duplicate[0], duplicate[1], duplicate[0]],
            displayIsCurrent: { true }, settle: {})
        throw CheckFailure(description: "Duplicate window accepted")
    } catch ArrangementError.wrongWindows {}
    try check(duplicate.allSatisfy { $0.restores == 0 && $0.attempts == 0 })
    for stage: FakeError in [.prepare, .move, .read, .raise] {
        let windows = fresh()
        windows[1].failure = stage
        do {
            _ = try await Arrangement.apply(layout, to: windows, displayIsCurrent: { true }, settle: {})
            throw CheckFailure(description: "Expected adapter failure")
        } catch let issue as ArrangementFailure {
            try check(issue.reason as? FakeError == stage)
            try check(issue.unrestored.isEmpty && windows.allSatisfy { $0.isRestored() })
            try check(windows[2].restores == (stage == .prepare ? 0 : 1))
        }
    }
    let tooWide = fresh()
    tooWide[0].floorWidth = 1000
    tooWide[1].floorWidth = 1000
    do {
        _ = try await Arrangement.apply(layout, to: tooWide, displayIsCurrent: { true }, settle: {})
        throw CheckFailure(description: "Oversized windows accepted")
    } catch let issue as ArrangementFailure {
        try check(issue.reason as? LayoutError == .insufficientSpace(required: 2001, available: 1920))
        try check(tooWide.allSatisfy { $0.isRestored() })
    }
    let disconnected = fresh()
    var connected = true
    var waits = 0
    do {
        _ = try await Arrangement.apply(
            layout, to: disconnected, displayIsCurrent: { connected },
            settle: {
                waits += 1
                if waits == 2 { connected = false }
            })
        throw CheckFailure(description: "Display change ignored")
    } catch let issue as ArrangementFailure {
        try check(issue.reason as? ArrangementError == .displayChanged && waits == 2)
        try check(disconnected.allSatisfy { $0.attempts == 1 && $0.isRestored() })
    }
    let cancelled = fresh()
    let task = Task { @MainActor in
        var passes = 0
        do {
            _ = try await Arrangement.apply(
                layout, to: cancelled, displayIsCurrent: { true },
                settle: {
                    passes += 1
                    if passes == 2 { withUnsafeCurrentTask { $0?.cancel() } }
                })
            throw CheckFailure(description: "Cancellation ignored")
        } catch let issue as ArrangementFailure {
            try check(issue.reason is CancellationError && issue.unrestored.isEmpty)
            try check(cancelled.allSatisfy { $0.attempts == 1 && $0.isRestored() })
        }
    }
    try await task.value
    let changed = fresh()
    changed[1].changeAfterRaise = true
    do {
        _ = try await Arrangement.apply(layout, to: changed, displayIsCurrent: { true }, settle: {})
        throw CheckFailure(description: "Changed frames accepted")
    } catch let issue as ArrangementFailure {
        try check(issue.reason as? ArrangementError == .cannotFit)
        try check(changed.allSatisfy { $0.isRestored() })
    }
    let invisible = fresh()
    invisible[0].hidden = true
    invisible[1].failure = .restore
    do {
        _ = try await Arrangement.apply(layout, to: invisible, displayIsCurrent: { true }, settle: {})
        throw CheckFailure(description: "Hidden window accepted")
    } catch let issue as ArrangementFailure {
        try check(issue.reason as? ArrangementError == .notVisible)
        try check(issue.unrestored == [1] && invisible.allSatisfy { $0.restores == 1 })
    }
    let stubborn = fresh()
    stubborn[2].frozen = true
    do {
        _ = try await Arrangement.apply(layout, to: stubborn, displayIsCurrent: { true }, settle: {})
        throw CheckFailure(description: "Unresponsive window accepted")
    } catch let issue as ArrangementFailure {
        try check(issue.reason as? ArrangementError == .cannotFit)
        try check(stubborn[2].attempts == 5 && stubborn.allSatisfy { $0.isRestored() })
    }
}

/// The caller supplies screens in system order, primary first. Pinned screens never
/// fall back to another display. The menu app keeps pins only while it is running.
public enum ScreenChoice: Equatable, Sendable {
    case automatic, primary, pointer
    case pinned(UInt32)

    public func index(in ids: [UInt32], pointer: UInt32?) -> Int? {
        guard !ids.isEmpty else { return nil }
        switch self {
        case .automatic: return ids.count > 1 ? 1 : 0
        case .primary: return 0
        case .pointer: return pointer.flatMap { ids.firstIndex(of: $0) }
        case .pinned(let value): return ids.firstIndex(of: value)
        }
    }
}

/// Rank eligible windows without reading titles. Adapters filter dialogs, full-screen
/// and fixed-size windows before ranking. Negative scores mean ineligible.
public struct WindowPreference: Equatable, Sendable {
    public let main: Bool
    public let focused: Bool
    public let onTarget: Bool
    public let concealed: Bool
    public let standard: Bool

    public init(main: Bool, focused: Bool, onTarget: Bool, concealed: Bool, standard: Bool) {
        self.main = main
        self.focused = focused
        self.onTarget = onTarget
        self.concealed = concealed
        self.standard = standard
    }

    public func score(includeConcealed: Bool) -> Int {
        if concealed && !includeConcealed { return -1 }
        var result = concealed ? 0 : 16
        if standard { result += 8 }
        if main { result += 4 }
        if focused { result += 2 }
        if onTarget { result += 1 }
        return result
    }
}

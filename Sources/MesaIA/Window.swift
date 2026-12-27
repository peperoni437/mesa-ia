import AppKit
import ApplicationServices
import MesaLayout

enum AppError: LocalizedError {
    case message(String)
    case window(String)
    case display

    var errorDescription: String? {
        switch self {
        case .message(let value): value
        case .window(let name):
            text(
                "Could not adjust a window in \(name). Check that its window is open, resizable and on this desktop.",
                "No se pudo ajustar una ventana de \(name). Comprueba que esté abierta, en este escritorio y admita cambios de tamaño."
            )
        case .display:
            text(
                "Select a connected display and try again.",
                "Elige una pantalla conectada y vuelve a intentarlo.")
        }
    }
}

private func read(_ element: AXUIElement, _ key: String) -> CFTypeRef? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, key as CFString, &value) == .success else { return nil }
    return value
}

private func flag(_ element: AXUIElement, _ key: String) -> Bool {
    read(element, key) as? Bool == true
}

private func writable(_ element: AXUIElement, _ key: String) -> Bool {
    var value = DarwinBoolean(false)
    return AXUIElementIsAttributeSettable(element, key as CFString, &value) == .success && value.boolValue
}

private func rectangle(_ element: AXUIElement) -> CGRect? {
    guard let pos = read(element, kAXPositionAttribute), let size = read(element, kAXSizeAttribute),
        CFGetTypeID(pos) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID()
    else { return nil }
    var frame = CGRect.zero
    guard AXValueGetValue(pos as! AXValue, .cgPoint, &frame.origin),
        AXValueGetValue(size as! AXValue, .cgSize, &frame.size),
        Frame(measured: frame) != nil
    else { return nil }
    return frame
}

@MainActor
final class NativeWindow: WindowHandle {
    private let app: NSRunningApplication
    private let element: AXUIElement
    private let original: CGRect
    private let wasMinimized: Bool
    private let wasHidden: Bool

    private init(app: NSRunningApplication, element: AXUIElement, original: CGRect, minimized: Bool) {
        self.app = app
        self.element = element
        self.original = original
        wasMinimized = minimized
        wasHidden = app.isHidden
    }

    private var failure: AppError { .window(app.localizedName ?? "App") }

    static func choose(
        bundle: String, screen: Display, includeConcealed: Bool,
        excluding chosen: [NativeWindow]
    ) -> NativeWindow? {
        var best: NativeWindow?
        var bestScore = -1
        for app in NSRunningApplication.runningApplications(withBundleIdentifier: bundle)
        where !app.isTerminated {
            let root = AXUIElementCreateApplication(app.processIdentifier)
            AXUIElementSetMessagingTimeout(root, 1)
            var list = read(root, kAXWindowsAttribute) as? [AXUIElement] ?? []
            for key in [kAXFocusedWindowAttribute, kAXMainWindowAttribute] {
                guard let object = read(root, key), CFGetTypeID(object) == AXUIElementGetTypeID() else {
                    continue
                }
                let candidate = object as! AXUIElement
                if !list.contains(where: { CFEqual(candidate, $0) }) { list.append(candidate) }
            }
            for item in list {
                AXUIElementSetMessagingTimeout(item, 1)
                guard !chosen.contains(where: { CFEqual($0.element, item) }),
                    !flag(item, "AXFullScreen"), !flag(item, kAXModalAttribute),
                    let frame = rectangle(item), writable(item, kAXSizeAttribute),
                    writable(item, kAXPositionAttribute)
                else { continue }
                let role = read(item, kAXSubroleAttribute) as? String
                let standard = role == kAXStandardWindowSubrole
                let fallback =
                    (role == nil || role == kAXUnknownSubrole) && frame.width > 480 && frame.height > 420
                guard standard || fallback else { continue }
                let minimized = flag(item, kAXMinimizedAttribute)
                let pref = WindowPreference(
                    main: flag(item, kAXMainAttribute), focused: flag(item, kAXFocusedAttribute),
                    onTarget: screen.bounds.contains(CGPoint(x: frame.midX, y: frame.midY)),
                    concealed: minimized || app.isHidden, standard: standard)
                let score = pref.score(includeConcealed: includeConcealed)
                if score > bestScore {
                    let candidate = NativeWindow(
                        app: app, element: item, original: frame, minimized: minimized)
                    if !pref.concealed && !candidate.isVisible() { continue }
                    best = candidate
                    bestScore = score
                }
            }
        }
        return best
    }

    private func write(_ key: String, _ value: CFTypeRef) throws {
        guard !app.isTerminated, !flag(element, "AXFullScreen"),
            AXUIElementSetAttributeValue(element, key as CFString, value) == .success
        else { throw failure }
    }

    private func move(_ location: CGPoint) throws {
        var point = location
        guard let value = AXValueCreate(.cgPoint, &point) else { throw failure }
        try write(kAXPositionAttribute, value)
    }

    private func resize(_ dimensions: CGSize) throws {
        var size = dimensions
        guard let value = AXValueCreate(.cgSize, &size) else { throw failure }
        try write(kAXSizeAttribute, value)
    }

    private func apply(_ target: CGRect) throws {
        guard let current = rectangle(element) else { throw failure }
        if current == target { return }
        if current.width > target.width || current.height > target.height {
            try resize(
                CGSize(width: min(current.width, target.width), height: min(current.height, target.height)))
        }
        try move(target.origin)
        try resize(target.size)
        try move(target.origin)
    }

    func prepare() throws {
        if wasHidden && app.isHidden { app.unhide() }
        if wasMinimized { try write(kAXMinimizedAttribute, kCFBooleanFalse) }
    }

    func place(_ frame: Frame) throws { try apply(frame.rect) }

    func measure() throws -> Frame {
        guard let rect = rectangle(element), let frame = Frame(measured: rect) else { throw failure }
        return frame
    }

    func raise() throws {
        guard AXUIElementPerformAction(element, kAXRaiseAction as CFString) == .success else { throw failure }
    }

    // Match only geometry, process ID and layer. Never request a screen image or read a title.
    func isVisible() -> Bool {
        guard !app.isHidden, !app.isTerminated, !flag(element, kAXMinimizedAttribute),
            let target = rectangle(element),
            let metadata = CGWindowListCopyWindowInfo(
                [.optionOnScreenOnly, .excludeDesktopElements],
                kCGNullWindowID) as? [[String: Any]]
        else { return false }
        return metadata.contains { row in
            guard row[kCGWindowOwnerPID as String] as? Int32 == app.processIdentifier,
                row[kCGWindowLayer as String] as? Int == 0,
                let bounds = row[kCGWindowBounds as String] as? [String: Any],
                let rect = CGRect(dictionaryRepresentation: bounds as CFDictionary)
            else { return false }
            return abs(rect.midX - target.midX) < 10 && abs(rect.midY - target.midY) < 36
                && abs(rect.width - target.width) < 10 && abs(rect.height - target.height) < 55
        }
    }

    func restore() throws {
        // Even when the original display is gone, try to recover visibility state.
        defer {
            if wasMinimized { try? write(kAXMinimizedAttribute, kCFBooleanTrue) }
            if wasHidden { app.hide() }
        }
        guard Display.available.contains(where: { $0.bounds.intersects(original) }) else {
            throw AppError.display
        }
        try apply(original)
    }

    func isRestored() -> Bool {
        guard let current = rectangle(element), !app.isTerminated, app.isHidden == wasHidden,
            flag(element, kAXMinimizedAttribute) == wasMinimized
        else { return false }
        return abs(current.width - original.width) <= 2 && abs(current.height - original.height) <= 2
            && abs(current.minX - original.minX) <= 2 && abs(current.minY - original.minY) <= 2
    }
}

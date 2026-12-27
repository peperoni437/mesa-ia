import AppKit
import MesaLayout

extension Frame {
    var rect: CGRect { CGRect(x: x, y: y, width: width, height: height) }

    init?(measured rect: CGRect) {
        guard let x = Int(exactly: rect.origin.x.rounded()), let y = Int(exactly: rect.origin.y.rounded()),
            let width = Int(exactly: rect.width.rounded()), let height = Int(exactly: rect.height.rounded()),
            width > 0, height > 0
        else { return nil }
        self.init(x: x, y: y, width: width, height: height)
    }
}

struct Display: Equatable {
    let id: UInt32
    let name: String
    let bounds: CGRect
    let area: Frame

    var label: String { "\(name) · \(area.width) × \(area.height)" }

    @MainActor static var available: [Display] {
        let screens = NSScreen.screens
        guard let primary = screens.first else { return [] }
        // AppKit uses bottom-left coordinates. AX uses the primary screen's top left.
        func converted(_ rect: CGRect) -> CGRect {
            CGRect(
                x: rect.minX.rounded(.up), y: (primary.frame.maxY - rect.maxY).rounded(.up),
                width: rect.maxX.rounded(.down) - rect.minX.rounded(.up),
                height: rect.maxY.rounded(.down) - rect.minY.rounded(.up))
        }
        var result: [Display] = []
        for screen in screens {
            let frame = converted(screen.frame)
            guard !result.contains(where: { $0.bounds == frame }),
                let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber,
                let area = Frame(measured: converted(screen.visibleFrame).intersection(frame))
            else { continue }
            result.append(
                Display(id: number.uint32Value, name: screen.localizedName, bounds: frame, area: area))
        }
        return result
    }

    @MainActor static func selected(_ choice: ScreenChoice) -> Display? {
        let screens = available
        let pointer = NSEvent.mouseLocation
        let id =
            NSScreen.screens.first { $0.frame.contains(pointer) }?
            .deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
        guard let index = choice.index(in: screens.map(\.id), pointer: id?.uint32Value) else { return nil }
        return screens[index]
    }

    @MainActor var current: Bool { Self.available.contains(self) }
}

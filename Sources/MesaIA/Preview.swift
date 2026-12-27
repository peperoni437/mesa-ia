import AppKit
import MesaLayout

@MainActor
final class Preview: NSView {
    private let area: Frame
    private let frames: [Frame]

    override var isFlipped: Bool { true }

    init(area: Frame, frames: [Frame]) {
        self.area = area
        self.frames = frames
        super.init(frame: NSRect(x: 0, y: 0, width: 400, height: 214))
        setAccessibilityElement(false)
    }

    required init?(coder: NSCoder) { nil }

    override func draw(_ dirtyRect: NSRect) {
        let scale = min(
            (bounds.width - 16) / CGFloat(area.width), (bounds.height - 16) / CGFloat(area.height))
        let x = (bounds.width - CGFloat(area.width) * scale) / 2
        let y = (bounds.height - CGFloat(area.height) * scale) / 2
        NSColor(srgbRed: 0.06, green: 0.1, blue: 0.15, alpha: 1).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 12, yRadius: 12).fill()
        let colors: [NSColor] = [
            NSColor(srgbRed: 0.44, green: 0.89, blue: 0.77, alpha: 1),
            NSColor(srgbRed: 1, green: 0.64, blue: 0.51, alpha: 1),
            NSColor(srgbRed: 0.52, green: 0.73, blue: 1, alpha: 1),
            NSColor(srgbRed: 0.77, green: 0.67, blue: 1, alpha: 1),
        ]
        for (index, frame) in frames.enumerated() {
            let tile = NSRect(
                x: x + CGFloat(frame.x - area.x) * scale, y: y + CGFloat(frame.y - area.y) * scale,
                width: CGFloat(frame.width) * scale, height: CGFloat(frame.height) * scale)
            guard tile.width > 2, tile.height > 2 else { continue }
            let r = min(7, tile.width / 4, tile.height / 4)
            colors[index % colors.count].setFill()
            NSBezierPath(roundedRect: tile.insetBy(dx: 0.6, dy: 0.6), xRadius: r, yRadius: r).fill()
            let label = String(index + 1) as NSString
            let attributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.boldSystemFont(ofSize: 16),
                .foregroundColor: NSColor(srgbRed: 0.05, green: 0.14, blue: 0.2, alpha: 1),
            ]
            let size = label.size(withAttributes: attributes)
            if tile.width > size.width + 3 && tile.height > size.height + 3 {
                label.draw(
                    at: NSPoint(x: tile.midX - size.width / 2, y: tile.midY - size.height / 2),
                    withAttributes: attributes)
            }
        }
    }
}

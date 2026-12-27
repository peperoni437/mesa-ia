import AppKit

// Generate the entire icon set from source. There are no external image assets.
let root = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let space = CGColorSpace(name: CGColorSpace.sRGB)!

func color(_ value: Int) -> CGColor {
    CGColor(
        colorSpace: space,
        components: [
            CGFloat(value >> 16 & 255) / 255,
            CGFloat(value >> 8 & 255) / 255,
            CGFloat(value & 255) / 255, 1,
        ])!
}

func render(_ pixels: Int, filename: String) throws {
    let c = CGContext(
        data: nil, width: pixels, height: pixels, bitsPerComponent: 8,
        bytesPerRow: pixels * 4, space: space,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.scaleBy(x: CGFloat(pixels) / 1024, y: CGFloat(pixels) / 1024)
    func fill(_ rect: CGRect, _ radius: CGFloat, _ top: Int, _ bottom: Int) {
        let gradient = CGGradient(
            colorsSpace: space, colors: [color(top), color(bottom)] as CFArray, locations: nil)!
        c.saveGState()
        c.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
        c.clip()
        c.drawLinearGradient(
            gradient, start: CGPoint(x: rect.midX, y: rect.maxY),
            end: CGPoint(x: rect.midX, y: rect.minY), options: [])
        c.restoreGState()
    }
    let base = CGRect(x: 96, y: 96, width: 832, height: 832)
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -18), blur: 40, color: color(0x020712).copy(alpha: 0.45))
    c.setFillColor(color(0x122135))
    c.addPath(CGPath(roundedRect: base, cornerWidth: 200, cornerHeight: 200, transform: nil))
    c.fillPath()
    c.restoreGState()
    fill(base, 200, 0x647D97, 0x192A40)
    fill(base.insetBy(dx: 8, dy: 8), 193, 0x263850, 0x0B1422)
    for (index, palette) in [(0xA1FCE0, 0x2BB995), (0xFFD3A7, 0xF47760), (0xACD5FF, 0x4A8BEF)].enumerated() {
        let x = 206 + 212 * index
        let box = CGRect(x: x, y: 268, width: 188, height: 488)
        fill(box, 47, palette.0, palette.1)
        if pixels >= 32 {
            fill(CGRect(x: x + 44, y: 666, width: 100, height: 23), 11.5, 0x25364D, 0x101927)
        }
    }
    let rep = NSBitmapImageRep(cgImage: c.makeImage()!)
    let data = rep.representation(using: .png, properties: [:])!
    try data.write(to: root.appendingPathComponent(filename))
}

for size in [16, 32, 128, 256, 512] {
    try render(size, filename: "icon_\(size)x\(size).png")
    try render(size * 2, filename: "icon_\(size)x\(size)@2x.png")
}

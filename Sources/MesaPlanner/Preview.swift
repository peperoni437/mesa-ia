import Foundation
import MesaLayout

/// Draw only calculated numbers and fixed labels. User-supplied paths never enter the SVG.
func preview(layout: Layout, frames: [Frame]) -> String {
    let area = layout.area
    let scale = min(964 / Double(area.width), 520 / Double(area.height))
    // Keep even one-point tiles nonzero at the largest accepted display size.
    func scaled(_ value: Int) -> Double { (Double(value) * scale * 100_000).rounded() / 100_000 }
    let width = scaled(area.width)
    let height = scaled(area.height)
    let ox = 512 - width / 2
    let oy = 338 - height / 2
    let colors = ["6FE4C4", "FFA382", "86B9FF", "C5ACFF", "F0CE80", "72D4E5", "FF9CBB", "B0DB8B"]
    let axis = layout.axis == .columns ? "columns" : "rows"
    let dimensions = "\(area.width) × \(area.height) pt"
    var lines = [
        #"<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="662" viewBox="0 0 1024 662" role="img" aria-labelledby="title description">"#,
        "<title id=\"title\">Mesa IA · \(dimensions)</title>",
        "<desc id=\"description\">\(frames.count) \(axis). "
            + frames.map { "\($0.width) by \($0.height) points" }.joined(separator: ", ") + ".</desc>",
        ##"<rect width="1024" height="662" rx="26" fill="#101825"/>"##,
        ##"<g font-family="-apple-system, BlinkMacSystemFont, Helvetica, Arial, sans-serif" fill="#F5F7FD">"##,
    ]
    for i in 0..<3 {
        lines.append(
            "<rect x=\"\(34 + i * 11)\" y=\"28\" width=\"8\" height=\"22\" rx=\"3\" fill=\"#\(colors[i])\"/>")
    }
    lines += [
        #"<text x="78" y="49" font-size="27" font-weight="700">Mesa IA</text>"#,
        ##"<text x="990" y="47" font-size="21" fill="#C5CFE0" text-anchor="end">\##(dimensions)</text>"##,
        ##"<rect x="\##(ox)" y="\##(oy)" width="\##(width)" height="\##(height)" rx="12" fill="#203044"/>"##,
    ]
    for (index, frame) in frames.enumerated() {
        let x = ox + scaled(frame.x - area.x)
        let y = oy + scaled(frame.y - area.y)
        let w = scaled(frame.width)
        let h = scaled(frame.height)
        let r = min(13, min(w, h) / 5)
        let center = w / 2
        let color = colors[index]
        let tile = layout.tiles[index]
        let dimension = layout.axis == .columns ? frame.width : frame.height
        lines += [
            ##"<g transform="translate(\##(x) \##(y))" fill="#0C2432">"##,
            ##"<rect width="\##(w)" height="\##(h)" rx="\##(r)" fill="#\##(color)"/>"##,
        ]
        if w >= 80 && h >= 110 {
            lines.append(#"<text x="17" y="34" font-size="16" font-weight="600">0\#(index + 1)</text>"#)
        }
        if w >= 124 && h >= 54 {
            let font = min(52, Int(w / 4.8), Int(h / 2.5))
            lines.append(
                #"<text x="\#(center)" y="\#(h / 2 + Double(font) / 3)" text-anchor="middle" font-size="\#(font)" font-weight="700">\#(dimension)</text>"#
            )
        }
        if w >= 190 && h >= 150 {
            lines.append(
                #"<text x="\#(center)" y="\#(h - 22)" font-size="16" text-anchor="middle">min \#(tile.minimum) · weight \#(tile.weight)</text>"#
            )
        }
        lines.append("</g>")
    }
    lines += [
        ##"<text x="34" y="636" font-size="19" fill="#C5CFE0">\##(frames.count) \##(axis) · \##(layout.gap) pt gap · \##(layout.inset) pt inset</text>"##,
        ##"<text x="990" y="636" text-anchor="end" font-size="19" fill="#C5CFE0">mesa-plan --svg</text>"##,
        "</g>",
        "</svg>",
    ]
    return lines.joined(separator: "\n")
}

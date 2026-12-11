import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Draws ShutterDrop's brand files from LogoGeometry: the app icon PNGs,
// logo.svg, the marks without a tile, the wordmarks and the lockups.
//
// Build and run from the repo root (see README.md in this folder):
//   swiftc tools/brandkit/main.swift ShutterDrop/LogoGeometry.swift -o /tmp/brandkit
//   /tmp/brandkit <DMSans variable .ttf> <out dir>
let args = CommandLine.arguments
guard args.count == 3 else {
    print("Usage: brandkit <DMSans variable .ttf> <out dir>")
    exit(1)
}
let outDir = URL(fileURLWithPath: args[2])

// MARK: Colours

let saffron = 0xF5CB5C, graphite = 0x333533, sage = 0xCFDBD5, deepSaffron = 0xC8921A, offWhite = 0xE8EDDF

func cg(_ hex: Int) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
}
func css(_ hex: Int) -> String { String(format: "#%06X", hex) }

// MARK: App icon PNGs

/// background nil = transparent, with the gaps cut out rather than painted.
func renderIcon(_ name: String, background: Int?, blades: Int, drop: Int) {
    let px = 1024, s = CGFloat(px) / 100
    let ctx = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: (background != nil ? CGImageAlphaInfo.noneSkipLast : .premultipliedLast).rawValue)!
    ctx.translateBy(x: 0, y: CGFloat(px)); ctx.scaleBy(x: s, y: -s)   // y down, 100-unit grid
    if let background { ctx.setFillColor(cg(background)); ctx.fill(CGRect(x: 0, y: 0, width: 100, height: 100)) }
    let all = CGMutablePath(); LogoGeometry.blades().forEach { all.addPath($0) }
    ctx.addPath(all); ctx.setFillColor(cg(blades)); ctx.fillPath()
    ctx.addPath(all); ctx.setLineWidth(LogoGeometry.gap); ctx.setLineJoin(.round)
    if let background { ctx.setStrokeColor(cg(background)) } else { ctx.setBlendMode(.clear) }
    ctx.strokePath(); ctx.setBlendMode(.normal)
    ctx.addPath(LogoGeometry.drop()); ctx.setFillColor(cg(drop)); ctx.fillPath()
    let dest = CGImageDestinationCreateWithURL(outDir.appendingPathComponent(name) as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
    CGImageDestinationFinalize(dest)
}

renderIcon("AppIcon.png", background: saffron, blades: graphite, drop: graphite)
renderIcon("AppIcon-Dark.png", background: nil, blades: saffron, drop: saffron)        // the system supplies the dark backdrop
renderIcon("AppIcon-Tinted.png", background: 0x000000, blades: 0xC4C4C4, drop: 0xFFFFFF)

// MARK: SVG

func f(_ v: CGFloat) -> String {
    String(format: "%.2f", v).replacingOccurrences(of: #"\.?0+$"#, with: "", options: .regularExpression)
}

func svgPath(_ path: CGPath) -> String {
    var d = ""
    path.applyWithBlock { el in
        let p = el.pointee.points
        switch el.pointee.type {
        case .moveToPoint: d += "M\(f(p[0].x)) \(f(p[0].y))"
        case .addLineToPoint: d += "L\(f(p[0].x)) \(f(p[0].y))"
        case .addQuadCurveToPoint: d += "Q\(f(p[0].x)) \(f(p[0].y)) \(f(p[1].x)) \(f(p[1].y))"
        case .addCurveToPoint: d += "C\(f(p[0].x)) \(f(p[0].y)) \(f(p[1].x)) \(f(p[1].y)) \(f(p[2].x)) \(f(p[2].y))"
        case .closeSubpath: d += "Z"
        @unknown default: break
        }
    }
    return d
}

let bladesD = LogoGeometry.blades().map(svgPath).joined()
let icon = """
<rect width="100" height="100" rx="\(f(LogoGeometry.tileCornerRadius))" fill="\(css(saffron))"/>
<path d="\(bladesD)" fill="\(css(graphite))" stroke="\(css(saffron))" stroke-width="\(f(LogoGeometry.gap))" stroke-linejoin="round"/>
<path d="\(svgPath(LogoGeometry.drop()))" fill="\(css(graphite))"/>
"""

/// sized adds width and height, which Xcode's asset catalog wants alongside the viewBox.
func write(_ name: String, width: CGFloat, height: CGFloat, sized: Bool = false, _ body: String) {
    let size = sized ? " width=\"\(f(width))\" height=\"\(f(height))\"" : ""
    let svg = """
    <svg xmlns="http://www.w3.org/2000/svg"\(size) viewBox="0 0 \(f(width)) \(f(height))" role="img" aria-label="ShutterDrop">
    \(body)
    </svg>

    """
    try! svg.write(to: outDir.appendingPathComponent(name), atomically: true, encoding: .utf8)
}

write("logo.svg", width: 100, height: 100, icon)

// MARK: Mark without its tile

// The gaps are cut out of the blades, so the mark sits on any background.
let rim = LogoGeometry.rimRadius + LogoGeometry.gap
let bladesPath = CGMutablePath(); LogoGeometry.blades().forEach { bladesPath.addPath($0) }
let gapped = bladesPath.subtracting(bladesPath.copy(strokingWithWidth: LogoGeometry.gap, lineCap: .butt, lineJoin: .round, miterLimit: 10))
var toCorner = CGAffineTransform(translationX: rim - 50, y: rim - 50)
for (name, blades, drop) in [("sage", sage, saffron), ("offwhite", offWhite, saffron), ("graphite", graphite, deepSaffron), ("graphite-mono", graphite, graphite)] {
    write("shutterdrop-mark-\(name).svg", width: 2 * rim, height: 2 * rim, """
    <path fill="\(css(blades))" d="\(svgPath(gapped.copy(using: &toCorner)!))"/>
    <path fill="\(css(drop))" d="\(svgPath(LogoGeometry.drop().copy(using: &toCorner)!))"/>
    """)
}

// MARK: Wordmark and lockups

let base = (CTFontManagerCreateFontDescriptorsFromURL(URL(fileURLWithPath: args[1]) as CFURL) as! [CTFontDescriptor])[0]
func dmSans(weight: Int, size: CGFloat) -> CTFont {
    let d = CTFontDescriptorCreateCopyWithAttributes(base, [kCTFontVariationAttribute: [0x7767_6874: weight, 0x6F70_737A: 36]] as CFDictionary)
    return CTFontCreateWithFontDescriptor(d, size, nil)
}

struct Word { var shutter: CGPath; var drop: CGPath; var bounds: CGRect }

/// "shutter" at 400 and "drop" at 500, tracked in by 2.6%, baseline at y = 0, y down.
func word(size: CGFloat) -> Word {
    let s = NSMutableAttributedString()
    for (text, weight) in [("shutter", 400), ("drop", 500)] {
        s.append(NSAttributedString(string: text, attributes: [
            kCTFontAttributeName as NSAttributedString.Key: dmSans(weight: weight, size: size),
            kCTKernAttributeName as NSAttributedString.Key: -0.026 * size,
        ]))
    }
    let shutter = CGMutablePath(), drop = CGMutablePath()
    var index = 0
    for run in CTLineGetGlyphRuns(CTLineCreateWithAttributedString(s)) as! [CTRun] {
        let font = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] as! CTFont
        let n = CTRunGetGlyphCount(run)
        var glyphs = [CGGlyph](repeating: 0, count: n), pos = [CGPoint](repeating: .zero, count: n)
        CTRunGetGlyphs(run, CFRange(location: 0, length: n), &glyphs)
        CTRunGetPositions(run, CFRange(location: 0, length: n), &pos)
        for i in 0..<n {
            var t = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: pos[i].x, ty: 0)
            if let g = CTFontCreatePathForGlyph(font, glyphs[i], &t) { (index < 7 ? shutter : drop).addPath(g) }
            index += 1
        }
    }
    let all = CGMutablePath(); all.addPath(shutter); all.addPath(drop)
    return Word(shutter: shutter, drop: drop, bounds: all.boundingBoxOfPath)
}

func paths(_ w: Word, shutter: Int, drop: Int, dx: CGFloat, dy: CGFloat) -> String {
    var t = CGAffineTransform(translationX: dx, y: dy)
    return """
    <path fill="\(css(shutter))" d="\(svgPath(w.shutter.copy(using: &t)!))"/>
    <path fill="\(css(drop))" d="\(svgPath(w.drop.copy(using: &t)!))"/>
    """
}

for (suffix, shutter, drop) in [("dark", sage, saffron), ("light", graphite, deepSaffron)] {
    // Horizontal: wordmark centred on the icon between ascender top and baseline.
    let h = word(size: 72)
    let hy = 50 - h.bounds.minY / 2
    write("shutterdrop-horizontal-\(suffix).svg", width: 128 + h.bounds.width, height: max(100, h.bounds.maxY + hy),
          icon + "\n" + paths(h, shutter: shutter, drop: drop, dx: 128 - h.bounds.minX, dy: hy))

    // Stacked: icon centred above the wordmark.
    let s = word(size: 52)
    let width = max(100, s.bounds.width), sy = 128 - s.bounds.minY
    write("shutterdrop-stacked-\(suffix).svg", width: width, height: sy + s.bounds.maxY,
          "<g transform=\"translate(\(f((width - 100) / 2)) 0)\">\n\(icon)\n</g>\n"
            + paths(s, shutter: shutter, drop: drop, dx: (width - s.bounds.width) / 2 - s.bounds.minX, dy: sy))

    // Wordmark alone, tight to the letters.
    let w = word(size: 100)
    write("shutterdrop-wordmark-\(suffix).svg", width: w.bounds.width, height: w.bounds.height,
          paths(w, shutter: shutter, drop: drop, dx: -w.bounds.minX, dy: -w.bounds.minY))
}

// Single colour, for photos and busy backgrounds.
let mono = word(size: 100)
for (suffix, colour) in [("dark", offWhite), ("light", graphite)] {
    write("shutterdrop-wordmark-mono-\(suffix).svg", width: mono.bounds.width, height: mono.bounds.height,
          paths(mono, shutter: colour, drop: colour, dx: -mono.bounds.minX, dy: -mono.bounds.minY))
}

// The welcome screen's title (the app is dark only).
write("Wordmark.svg", width: mono.bounds.width, height: mono.bounds.height, sized: true,
      paths(mono, shutter: sage, drop: saffron, dx: -mono.bounds.minX, dy: -mono.bounds.minY))
print("ok")

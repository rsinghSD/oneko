import AppKit

/// The app icon: Neko sitting on a pixel crescent moon in the night sky, eyeing your cursor
/// (twinkling like a star), with a ball of yarn dangling from the moon's tip. Drawn with the
/// real sprite and toy art at 1024 px; `Oneko --export-iconset` scales it to every size.
enum AppIcon {
    static let side = 1024

    static func image(sprites: SpriteSheet) -> CGImage? {
        let s = CGFloat(side)
        guard let c = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        // macOS icon grid: a rounded square filling ~80%, with room for its shadow.
        let b = CGRect(x: s * 0.098, y: s * 0.098, width: s * 0.804, height: s * 0.804)
        let mid = CGPoint(x: s / 2, y: s / 2)
        func pos(_ fx: CGFloat, _ fy: CGFloat) -> CGPoint { CGPoint(x: b.minX + b.width * fx, y: b.minY + b.height * fy) }
        let path = CGPath(roundedRect: b, cornerWidth: b.width * 0.225, cornerHeight: b.width * 0.225, transform: nil)
        c.saveGState()
        c.setShadow(offset: CGSize(width: 0, height: -s * 0.012), blur: s * 0.03, color: CGColor(gray: 0, alpha: 0.35))
        c.addPath(path); c.setFillColor(color("141638")); c.fillPath()
        c.restoreGState()
        c.addPath(path); c.clip()
        let sky = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [color("3B3F8F"), color("141638")] as CFArray, locations: [0, 1])!
        c.drawLinearGradient(sky, start: CGPoint(x: 0, y: b.maxY), end: CGPoint(x: 0, y: b.minY), options: [])
        c.interpolationQuality = .none

        // The moon, stars, the dangling yarn, the cursor and the cat.
        let moon = CGPoint(x: mid.x - 60, y: mid.y - 40)
        pixelMoon(c, center: moon, r: 280, bite: CGPoint(x: moon.x + 140, y: moon.y + 110), br: 270, u: 16)
        for (fx, fy, size) in [(0.14, 0.86, 0), (0.46, 0.92, 1), (0.92, 0.46, 0)] as [(CGFloat, CGFloat, Int)] {
            sparkle(c, at: pos(fx, fy), size: size, u: 12, color: color("FFF1C1"))
        }
        let hang = CGPoint(x: moon.x + 250, y: moon.y - 130)
        let yarn = PixelArt.yarn
        c.setFillColor(color("F783AC")); c.fill(CGRect(x: hang.x, y: hang.y - 70, width: 10, height: 70))
        c.draw(yarn.image, in: CGRect(x: hang.x + 5 - CGFloat(yarn.width) * 8, y: hang.y - 70 - CGFloat(yarn.height) * 14,
                                      width: CGFloat(yarn.width) * 16, height: CGFloat(yarn.height) * 16))
        cursor(c, tip: pos(0.80, 0.88), u: 11, twinkle: color("FFE38A"))
        if let cat = sprites.image(for: .alert, frame: 0) {
            let box = opaque(cat), u: CGFloat = 13
            let at = CGPoint(x: moon.x - 90, y: moon.y - 200)   // sitting in the bowl of the crescent
            c.draw(cat, in: CGRect(x: (at.x - box.midX * u).rounded(), y: (at.y - box.minY * u).rounded(), width: 32 * u, height: 32 * u))
        }
        return c.makeImage()
    }

    /// The icon scaled to `px` (smoothly, so small sizes stay readable).
    static func image(sprites: SpriteSheet, px: Int) -> CGImage? {
        guard let big = image(sprites: sprites) else { return nil }
        if px == side { return big }
        guard let c = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        c.interpolationQuality = .high
        c.draw(big, in: CGRect(x: 0, y: 0, width: px, height: px))
        return c.makeImage()
    }

    /// A 1280×640 banner (GitHub's social preview size): the same night scene, with the name
    /// and a one-line description.
    static func banner(sprites: SpriteSheet, title: String, subtitle: String) -> CGImage? {
        let w = 1280, h = 640
        guard let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        let W = CGFloat(w), H = CGFloat(h)
        let sky = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [color("3B3F8F"), color("141638")] as CFArray, locations: [0, 1])!
        c.drawLinearGradient(sky, start: CGPoint(x: 0, y: H), end: .zero, options: [])
        c.interpolationQuality = .none
        for k in 0..<26 {   // a scattering of stars, kept off the text
            let x = W * CoatBody.hash(k, 3, 1), y = H * CoatBody.hash(k, 3, 2)
            if x < W * 0.5 && y > H * 0.28 && y < H * 0.72 { continue }
            sparkle(c, at: CGPoint(x: x, y: y), size: CoatBody.hash(k, 3, 3) > 0.8 ? 1 : 0, u: 8, color: color("FFF1C1"))
        }
        // The scene on the right: moon, cat, yarn, cursor.
        let moon = CGPoint(x: W * 0.70, y: H * 0.52)
        pixelMoon(c, center: moon, r: 200, bite: CGPoint(x: moon.x + 100, y: moon.y + 80), br: 193, u: 12)
        let hang = CGPoint(x: moon.x + 180, y: moon.y - 92)
        let yarn = PixelArt.yarn
        c.setFillColor(color("F783AC")); c.fill(CGRect(x: hang.x, y: hang.y - 44, width: 8, height: 44))
        c.draw(yarn.image, in: CGRect(x: hang.x + 4 - CGFloat(yarn.width) * 4.5, y: hang.y - 44 - CGFloat(yarn.height) * 8,
                                      width: CGFloat(yarn.width) * 9, height: CGFloat(yarn.height) * 9))
        cursor(c, tip: CGPoint(x: W * 0.93, y: H * 0.88), u: 8, twinkle: color("FFE38A"))
        if let cat = sprites.image(for: .alert, frame: 0) {
            let box = opaque(cat), u: CGFloat = 9
            let at = CGPoint(x: moon.x - 64, y: moon.y - 143)
            c.draw(cat, in: CGRect(x: (at.x - box.midX * u).rounded(), y: (at.y - box.minY * u).rounded(), width: 32 * u, height: 32 * u))
        }
        // The words on the left.
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: false)
        let t = NSAttributedString(string: title, attributes: [
            .font: NSFont.monospacedSystemFont(ofSize: 64, weight: .heavy), .foregroundColor: NSColor.white, .kern: 1])
        let d = NSAttributedString(string: subtitle, attributes: [
            .font: NSFont.monospacedSystemFont(ofSize: 26, weight: .medium), .foregroundColor: NSColor(red: 1, green: 0.945, blue: 0.757, alpha: 0.9)])
        t.draw(at: NSPoint(x: 96, y: H / 2 + 6))
        d.draw(at: NSPoint(x: 100, y: H / 2 - 44))
        NSGraphicsContext.restoreGraphicsState()
        return c.makeImage()
    }

    // MARK: - Pieces

    static func color(_ hex: String) -> CGColor {
        let c = RGBA(hex: hex)
        return CGColor(red: CGFloat(c.r) / 255, green: CGFloat(c.g) / 255, blue: CGFloat(c.b) / 255, alpha: 1)
    }

    static func pixelRows(_ c: CGContext, _ rows: [String], _ palette: [Character: CGColor], origin: CGPoint, u: CGFloat) {
        for (y, row) in rows.enumerated() {
            for (x, ch) in row.enumerated() {
                guard let col = palette[ch] else { continue }
                c.setFillColor(col)
                c.fill(CGRect(x: origin.x + CGFloat(x) * u, y: origin.y + CGFloat(rows.count - 1 - y) * u, width: u, height: u))
            }
        }
    }

    /// A pixel crescent on a grid of `u` px cells: a lit rim and a few soft craters.
    static func pixelMoon(_ c: CGContext, center m: CGPoint, r: CGFloat, bite: CGPoint, br: CGFloat, u: CGFloat) {
        let n = Int((r * 2 / u).rounded(.up)) + 2
        let x0 = (m.x - r).rounded(.down), y0 = (m.y - r).rounded(.down)
        func inMoon(_ i: Int, _ j: Int) -> Bool {
            let px = x0 + (CGFloat(i) + 0.5) * u, py = y0 + (CGFloat(j) + 0.5) * u
            return hypot(px - m.x, py - m.y) <= r && hypot(px - bite.x, py - bite.y) > br
        }
        for j in 0..<n {
            for i in 0..<n where inMoon(i, j) {
                let edge = !inMoon(i - 1, j) || !inMoon(i, j - 1)
                let crater = CoatBody.noise(Double(i), Double(j), scale: 3, seed: 17) > 0.7 && !edge
                c.setFillColor(color(edge ? "FFF6D2" : crater ? "F2CF6B" : "FFE9A0"))
                c.fill(CGRect(x: x0 + CGFloat(i) * u, y: y0 + CGFloat(j) * u, width: u, height: u))
            }
        }
    }

    static func sparkle(_ c: CGContext, at p: CGPoint, size: Int, u: CGFloat, color col: CGColor) {
        let rows: [String] = size == 0 ? ["w"] : size == 1 ? [" w ", "www", " w "] : ["  w  ", "  w  ", "wwWww", "  w  ", "  w  "]
        let half = CGFloat(rows.count) * u / 2
        pixelRows(c, rows, ["w": col, "W": CGColor(gray: 1, alpha: 1)], origin: CGPoint(x: (p.x - half).rounded(), y: (p.y - half).rounded()), u: u)
    }

    static let arrow = ["K          ", "KK         ", "KwK        ", "KwwK       ", "KwwwK      ", "KwwwwK     ", "KwwwwwK    ",
                                "KwwwwwwK   ", "KwwwwwwwK  ", "KwwwwKKKKK ", "KwwKwwK    ", "KwK KwwK   ", "KK  KwwK   ", "K    KwwK  ",
                                "     KwwK  ", "      KK   "]

    /// The mouse pointer with its tip at `tip`, twinkling like a star.
    static func cursor(_ c: CGContext, tip: CGPoint, u: CGFloat, twinkle: CGColor) {
        sparkle(c, at: CGPoint(x: tip.x - 2.5 * u, y: tip.y + 1.5 * u), size: 1, u: u * 0.8, color: twinkle)
        sparkle(c, at: CGPoint(x: tip.x + 10 * u, y: tip.y - 3 * u), size: 0, u: u * 0.8, color: twinkle)
        sparkle(c, at: CGPoint(x: tip.x - 3 * u, y: tip.y - 12 * u), size: 0, u: u * 0.8, color: twinkle)
        pixelRows(c, arrow, ["K": color("111111"), "w": color("FFFFFF")], origin: CGPoint(x: tip.x, y: tip.y - CGFloat(arrow.count) * u), u: u)
    }

    /// Painted pixels of an image, in its own pixel units (y-up).
    static func opaque(_ img: CGImage) -> CGRect {
        let w = img.width, h = img.height
        var buf = [UInt8](repeating: 0, count: w * h * 4)
        buf.withUnsafeMutableBytes { raw in
            CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?
                .draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        var r = CGRect.null
        for y in 0..<h { for x in 0..<w where buf[(y * w + x) * 4 + 3] > 0 { r = r.union(CGRect(x: x, y: h - 1 - y, width: 1, height: 1)) } }
        return r
    }
}

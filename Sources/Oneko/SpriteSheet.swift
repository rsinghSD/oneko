import AppKit

/// Coat colours, made by recolouring the classic sheet's outline and fill.
struct Skin {
    let id: String
    let title: String
    let outline: RGBA
    let fill: RGBA
    var accent: RGBA? = nil
    var pattern: CoatPattern = .solid
    /// Calico's second patch colour or Galaxy's bright stars (nil: the accent again).
    var accent2: RGBA? = nil
    /// A darker fill along the bottom and right of the outline.
    var shade = false
    /// The painter picked the outline to stand out against the fill.
    var autoOutline = false

    /// Changes whenever anything that affects the drawn coat does (saved coats get edited).
    var cacheKey: String {
        [id, outline.hex, String(outline.a), fill.hex, String(fill.a), accent?.hex ?? "-", accent2?.hex ?? "-",
         pattern.rawValue, shade ? "s" : ""].joined(separator: "|")
    }

    /// Saved coats are "coat-…"; the painter's working coat is `paintedID`.
    var isPainted: Bool { id == Skin.paintedID || id.hasPrefix(Skin.savedPrefix) }

    static let classicID = "classic"
    static let customID = "custom"
    static let paintedID = "painted"
    static let savedPrefix = "coat-"

    static let all: [Skin] = [
        Skin(id: classicID, title: "Classic", outline: RGBA(r: 0, g: 0, b: 0), fill: RGBA(r: 255, g: 255, b: 255)),
        Skin(id: "midnight", title: "Midnight", outline: RGBA(r: 236, g: 236, b: 242), fill: RGBA(r: 26, g: 26, b: 32)),
        Skin(id: "ginger", title: "Ginger", outline: RGBA(r: 92, g: 46, b: 14), fill: RGBA(r: 245, g: 161, b: 66)),
        Skin(id: "gray", title: "Gray", outline: RGBA(r: 40, g: 43, b: 48), fill: RGBA(r: 168, g: 173, b: 180)),
        Skin(id: "cream", title: "Cream", outline: RGBA(r: 107, g: 79, b: 42), fill: RGBA(r: 243, g: 224, b: 192)),
        Skin(id: "sakura", title: "Sakura", outline: RGBA(r: 122, g: 46, b: 74), fill: RGBA(r: 255, g: 198, b: 217)),
        Skin(id: "ghost", title: "Ghost", outline: RGBA(r: 120, g: 160, b: 220, a: 230), fill: RGBA(r: 255, g: 255, b: 255, a: 110)),
    ]

    /// A made-up coat, always the same one for the same seed: any colour, any pattern.
    static func random(seed: Int) -> Skin {
        var h = UInt64(truncatingIfNeeded: seed &+ 1) &* 0x9E37_79B9_7F4A_7C15
        func next() -> Double {
            h ^= h >> 31; h = h &* 0xBF58_476D_1CE4_E5B9; h ^= h >> 29
            return Double(h % 10_000) / 10_000
        }
        func color(_ hue: Double, _ sat: Double, _ bri: Double) -> RGBA {
            let i = Int(hue * 6) % 6, f = hue * 6 - Double(Int(hue * 6))
            let p = bri * (1 - sat), q = bri * (1 - f * sat), t = bri * (1 - (1 - f) * sat)
            let (r, g, b) = [(bri, t, p), (q, bri, p), (p, bri, t), (p, q, bri), (t, p, bri), (bri, p, q)][i]
            return RGBA(r: UInt8(r * 255), g: UInt8(g * 255), b: UInt8(b * 255))
        }
        let hue = next()
        let fill = color(hue, 0.25 + next() * 0.6, 0.55 + next() * 0.45)
        let accent = color((hue + 0.08 + next() * 0.3).truncatingRemainder(dividingBy: 1), 0.3 + next() * 0.6, 0.3 + next() * 0.6)
        let outline = color(hue, 0.5, 0.12 + next() * 0.2)
        let pattern = CoatPattern.allCases[Int(next() * Double(CoatPattern.allCases.count)) % CoatPattern.allCases.count]
        let accent2 = color((hue + 0.5).truncatingRemainder(dividingBy: 1), 0.4, 0.25 + next() * 0.3)
        return Skin(id: "random-\(seed)", title: "Random", outline: outline, fill: fill, accent: accent, pattern: pattern,
                    accent2: next() < 0.5 ? accent2 : nil)
    }
}

/// Where a hat sits on one frame (see `SpriteSheet.hatFit`).
struct HatFit: Equatable {
    /// The brim's bottom-centre, in cell pixels from the top-left.
    var x: CGFloat
    var y: CGFloat
    /// Facing west: the hat is mirrored (a Santa hat's tip flops behind).
    var flip = false
    /// Degrees, clockwise.
    var tilt: CGFloat = 0
}

/// The 256×128 oneko sheet: 8×4 frames of 32×32.
final class SpriteSheet {
    static let cellSize = 32

    private let sheet: CGImage
    private let width: Int
    /// Premultiplied RGBA8, top row first (phase 0 for an animated coat).
    private let pixels: [UInt8]
    /// An animated coat's whole sheet at each phase (empty: it doesn't move).
    private let phaseSheets: [CGImage]
    private var cache: [Int: CGImage] = [:]

    /// Animated coats are drawn in this many phases...
    static let phases = 8
    /// ...and this is the one showing (the app steps it a few times a second).
    static var phase = 0

    var isAnimated: Bool { !phaseSheets.isEmpty }

    private init(sheet: CGImage, pixels: [UInt8], width: Int, phaseSheets: [CGImage] = []) {
        self.sheet = sheet
        self.pixels = pixels
        self.width = width
        self.phaseSheets = phaseSheets
    }

    /// Loads a 256×128 PNG/GIF sheet in the classic layout; nil if missing or the wrong size.
    static func load(url: URL) -> SpriteSheet? {
        guard let image = NSImage(contentsOf: url),
              let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil),
              cg.width == 256, cg.height == 128
        else { return nil }
        var buf = [UInt8](repeating: 0, count: cg.width * cg.height * 4)
        let drawn: CGImage? = buf.withUnsafeMutableBytes { raw in
            guard let ctx = CGContext(data: raw.baseAddress, width: cg.width, height: cg.height,
                                      bitsPerComponent: 8, bytesPerRow: cg.width * 4,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return nil }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
            return ctx.makeImage()
        }
        guard let rgba = drawn else { return nil }
        return SpriteSheet(sheet: rgba, pixels: buf, width: cg.width)
    }

    static func load() -> SpriteSheet? {
        let candidates = [
            Bundle.main.url(forResource: "oneko", withExtension: "gif"),
            URL(fileURLWithPath: "Resources/oneko.gif"),   // `swift run` from the package folder
        ]
        for case let url? in candidates {
            if let s = load(url: url) { return s }
        }
        return nil
    }

    /// Same sheet with the black outline and white fill swapped for a skin's colours, and the
    /// skin's pattern painted onto each frame's body (every phase of an animated pattern).
    func recolored(_ skin: Skin) -> SpriteSheet {
        guard skin.id != Skin.classicID else { return self }
        let h = pixels.count / 4 / width
        let animated = skin.pattern.animated && skin.accent != nil
        let first = paint(skin, phase: 0)
        let img = PixelArt.makeImage(first, width: width, height: h) ?? sheet
        let phases = animated ? [img] + (1..<Self.phases).compactMap { PixelArt.makeImage(paint(skin, phase: $0), width: width, height: h) } : []
        return SpriteSheet(sheet: img, pixels: first, width: width, phaseSheets: phases)
    }

    /// One phase of a recoloured sheet, as premultiplied RGBA8.
    private func paint(_ skin: Skin, phase: Int) -> [UInt8] {
        let patterned = (skin.pattern != .solid && skin.accent != nil) || skin.shade
        let bodies = patterned ? self.bodies : []
        let n = Self.cellSize, cols = width / n
        let accent = skin.accent ?? skin.fill, accent2 = skin.accent2 ?? accent
        func color(_ m: CoatMark) -> RGBA {
            switch m {
            case .fill: return skin.fill
            case .accent: return accent
            case .accent2: return accent2
            case .shade: return skin.fill.shaded
            case .dim: return accent.mixed(skin.fill, 0.5)
            case .haze: return skin.fill.mixed(accent, 0.18)
            case .glow: return accent2.mixed(RGBA(r: 255, g: 255, b: 255), 0.7)
            }
        }
        let fire = skin.pattern == .fire && skin.accent != nil
        var out = [UInt8](repeating: 0, count: pixels.count)
        for i in stride(from: 0, to: pixels.count, by: 4) {
            var c = skin.fill
            let px = (i / 4) % width, py = (i / 4) / width
            if pixels[i + 3] <= 127 {
                guard fire, let m = bodies[(py / n) * cols + px / n].flameTip(x: px % n, y: py % n, phase: phase) else { continue }
                c = color(m)
            } else if isInk(at: i) {
                c = skin.outline
            } else if patterned {
                let body = bodies[(py / n) * cols + px / n]
                if body.isBody(px % n, py % n) {
                    c = color(body.mark(skin.pattern, x: px % n, y: py % n, shade: skin.shade, phase: phase))
                }
            }
            let a = UInt16(c.a)
            out[i] = UInt8(UInt16(c.r) * a / 255)
            out[i + 1] = UInt8(UInt16(c.g) * a / 255)
            out[i + 2] = UInt8(UInt16(c.b) * a / 255)
            out[i + 3] = c.a
        }
        return out
    }

    private func isInk(at i: Int) -> Bool { Int(pixels[i]) + Int(pixels[i + 1]) + Int(pixels[i + 2]) < 384 }

    /// Every frame's body, row by row, worked out once per sheet (all coats share the classic one).
    private lazy var bodies: [CoatBody] = {
        let n = Self.cellSize, cols = width / n, rows = pixels.count / 4 / width / n
        return (0..<(rows * cols)).map { cell in
            let ox = (cell % cols) * n, oy = (cell / cols) * n
            var kind = [CoatBody.Kind](repeating: .clear, count: n * n)
            for y in 0..<n {
                for x in 0..<n {
                    let i = ((oy + y) * width + ox + x) * 4
                    if pixels[i + 3] > 127 { kind[y * n + x] = isInk(at: i) ? .ink : .fill }
                }
            }
            var body = CoatBody(kind: kind)
            let fit = Self.hatFit(cell: cell)
            if fit.x == 16, !fit.flip, fit.tilt == 0, [27, 31, 26, 30, 23, 15, 22].contains(cell) {   // facing you
                body.muzzle = (16, Int(fit.y) + 5)
            }
            return body
        }
    }()

    /// The whole sheet as premultiplied RGBA8, top row first (for the crowd's GPU texture).
    var rgbaPixels: [UInt8] { pixels }

    func image(col: Int, row: Int) -> CGImage? {
        let phase = isAnimated ? Self.phase % phaseSheets.count : 0
        let key = phase * 32 + row * 8 + col
        if let hit = cache[key] { return hit }
        let s = Self.cellSize
        let img = (isAnimated ? phaseSheets[phase] : sheet).cropping(to: CGRect(x: col * s, y: row * s, width: s, height: s))
        cache[key] = img
        return img
    }

    func image(for name: SpriteName, frame: Int) -> CGImage? {
        let c = name.cell(at: frame)
        return image(col: c.col, row: c.row)
    }

    /// Is pixel (x, y) of a frame (top-left origin, 0..<32) painted? Used to make only the
    /// cat itself clickable.
    func isOpaque(_ name: SpriteName, frame: Int, x: Int, y: Int) -> Bool {
        guard x >= 0, y >= 0, x < Self.cellSize, y < Self.cellSize else { return false }
        let c = name.cell(at: frame)
        let px = c.col * Self.cellSize + x, py = c.row * Self.cellSize + y
        return pixels[(py * width + px) * 4 + 3] > 40
    }

    /// Where a hat sits on a frame: the brim's bottom-centre on the crown (cell pixels,
    /// top-left origin), mirrored when the cat faces west and tilted with its head. Tuned by
    /// hand for each of the 32 cells (the same for every coat: they share the classic sheet).
    static func hatFit(_ name: SpriteName, frame: Int) -> HatFit {
        let c = name.cell(at: frame)
        return hatFit(cell: c.row * 8 + c.col)
    }

    /// The same, by cell (row × 8 + column).
    static func hatFit(cell: Int) -> HatFit { hatFits[cell] ?? HatFit(x: 16, y: 8) }

    private static let hatFits: [Int: HatFit] = {
        func k(_ c: Int, _ r: Int) -> Int { r * 8 + c }
        return [
            k(3, 3): HatFit(x: 16, y: 8), k(7, 3): HatFit(x: 16, y: 8), k(3, 2): HatFit(x: 16, y: 8),     // idle, alert, tired
            k(1, 2): HatFit(x: 16, y: 6), k(1, 3): HatFit(x: 16, y: 6),                                   // N (back of the head)
            k(0, 2): HatFit(x: 21, y: 8, tilt: 15), k(0, 3): HatFit(x: 20, y: 6, tilt: 15),               // NE
            k(1, 0): HatFit(x: 12, y: 8, flip: true, tilt: -15), k(1, 1): HatFit(x: 11, y: 7, flip: true, tilt: -15),   // NW
            k(3, 0): HatFit(x: 25, y: 11), k(3, 1): HatFit(x: 26, y: 14),                                 // E
            k(4, 2): HatFit(x: 7, y: 11, flip: true), k(4, 3): HatFit(x: 6, y: 14, flip: true),           // W
            k(5, 1): HatFit(x: 24, y: 15), k(5, 2): HatFit(x: 23, y: 14),                                 // SE
            k(6, 1): HatFit(x: 9, y: 14, flip: true), k(5, 3): HatFit(x: 8, y: 16, flip: true),           // SW
            k(6, 3): HatFit(x: 16, y: 17), k(7, 2): HatFit(x: 16, y: 16),                                 // S: the face is mid-sprite
            k(7, 1): HatFit(x: 16, y: 16), k(6, 2): HatFit(x: 16, y: 16),                                 // scratching a wall below
            k(0, 0): HatFit(x: 16, y: 7), k(0, 1): HatFit(x: 16, y: 7),                                   // scratching a wall above
            k(2, 2): HatFit(x: 25, y: 6, tilt: 20), k(2, 3): HatFit(x: 25, y: 6, tilt: 20),               // scratching a wall to the right
            k(4, 0): HatFit(x: 8, y: 6, flip: true, tilt: -20), k(4, 1): HatFit(x: 8, y: 6, flip: true, tilt: -20),     // ...to the left
            k(2, 0): HatFit(x: 23, y: 17, tilt: 10), k(2, 1): HatFit(x: 23, y: 17, tilt: 10),             // sleeping (under the "Z z")
            k(5, 0): HatFit(x: 11, y: 11, flip: true, tilt: -10), k(6, 0): HatFit(x: 12, y: 11, flip: true, tilt: -15),
            k(7, 0): HatFit(x: 13, y: 10, flip: true, tilt: -10),                                         // scratching itself
        ]
    }()

    /// True for the dark outline pixels of the sprite art.
    private func isInk(x: Int, y: Int) -> Bool {
        let i = (y * width + x) * 4
        return pixels[i + 3] > 127 && Int(pixels[i]) + Int(pixels[i + 1]) + Int(pixels[i + 2]) < 384
    }

    /// The neko face, drawn pixel-for-pixel from the idle sprite as a template image so
    /// macOS tints it for light/dark menu bars (and the Touch Bar). One sprite pixel = one point.
    func menuBarIcon() -> NSImage {
        let origin = (x: 3 * 32 + 9, y: 3 * 32 + 3)   // head of the sitting cat: ears to chin
        let side = 15
        let icon = NSImage(size: NSSize(width: side, height: side))
        for scale in [1, 2] {
            let px = side * scale
            guard let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px,
                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
            else { continue }
            rep.size = NSSize(width: side, height: side)
            let data = rep.bitmapData!
            let stride = rep.bytesPerRow
            for y in 0..<px {
                for x in 0..<px {
                    let ink = isInk(x: origin.x + x / scale, y: origin.y + y / scale)
                    let i = y * stride + x * 4
                    data[i] = 0; data[i + 1] = 0; data[i + 2] = 0
                    data[i + 3] = ink ? 255 : 0
                }
            }
            icon.addRepresentation(rep)
        }
        icon.isTemplate = true
        icon.accessibilityDescription = "Oneko"
        return icon
    }
}

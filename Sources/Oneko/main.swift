import AppKit

if CommandLine.arguments.contains("--bench") {
    Bench.run()
    exit(0)
}

if CommandLine.arguments.contains("--selftest") {
    exit(SelfTest.run() ? 0 : 1)
}

// `Oneko --diagnose`: what Oneko sees of your displays and the Dock (for bug reports).
if CommandLine.arguments.contains("--diagnose") {
    _ = NSApplication.shared
    let p = WorldReader.dockPrefs()
    let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
    print("Oneko \(version) on macOS \(ProcessInfo.processInfo.operatingSystemVersionString)")
    print("Dock settings: edge \(p.edge), autohide \(p.autohide), tile \(Int(p.tile)) pt, delay \(p.delay) s")
    print("Dock contents: \(p.icons) icons, \(p.separators) separators -> about \(Int(WorldReader.dockLength(p))) pt long")
    print("Exact Dock size (Accessibility): \(WorldReader.exactDockAllowed ? "allowed" : "not allowed")"
          + (WorldReader.exactDockFrame().map { ", list frame \($0)" } ?? ""))
    let world = WorldReader.read()
    for (s, info) in zip(NSScreen.screens, world.screens) {
        let strip = WorldReader.dockStrip(frame: s.frame, visible: s.visibleFrame, cursor: world.cursor)
        print("Display \"\(s.localizedName)\"")
        print("  frame \(s.frame), visible \(s.visibleFrame)")
        print("  space kept for the Dock: \(strip.map { "\($0)" } ?? "none")")
        print("  Dock Oneko uses: \(info.dock.map { "\($0)" } ?? "none")")
    }
    exit(0)
}

guard let sprites = SpriteSheet.load() else {
    FileHandle.standardError.write("Oneko: could not load oneko.gif\n".data(using: .utf8)!)
    exit(1)
}

// Dev helper: `Oneko --crowd-png out.png` renders 6,000 crowd cats offscreen (real GPU code).
if let i = CommandLine.arguments.firstIndex(of: "--crowd-png"), i + 1 < CommandLine.arguments.count {
    let crowd = CrowdController()
    let screen = CGRect(x: 0, y: 0, width: 1146, height: 480)   // ultrawide-shaped
    let withHeap = CommandLine.arguments.contains("--with-heap")
    let heapBoxes = withHeap ? BoxHeap.layout(count: 120, screens: [screen], scale: 1) : []
    crowd.setHeap(heapBoxes)
    if crowd.selfCheck(count: 6000, sheets: (0..<12).map { sprites.recolored(Skin.random(seed: $0)) } + [sprites],
                       ticks: 120, cursor: CGPoint(x: 573, y: 240), screen: screen) != nil,
       let snap = crowd.lastSnapshot {
        var rgba = snap.pixels
        if withHeap, let under = BoxHeap().snapshot(heapBoxes, scale: 1, frame: screen) {   // heap window under the crowd
            for p in stride(from: 0, to: rgba.count, by: 4) where rgba[p + 3] == 0 {
                for k in 0..<4 { rgba[p + k] = under[p + k] }
            }
        }
        for p in stride(from: 0, to: rgba.count, by: 4) { rgba.swapAt(p, p + 2) }   // BGRA -> RGBA
        if let img = PixelArt.makeImage(rgba, width: snap.width, height: snap.height) {
            try? NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])?
                .write(to: URL(fileURLWithPath: CommandLine.arguments[i + 1]))
        }
    }
    exit(0)
}

// Dev helper: `Oneko --heap-png out.png [count]` draws a box heap offscreen (real GPU code).
if let i = CommandLine.arguments.firstIndex(of: "--heap-png"), i + 1 < CommandLine.arguments.count {
    let n = CommandLine.arguments.count > i + 2 ? Int(CommandLine.arguments[i + 2]) ?? 300 : 300
    let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
    if var px = BoxHeap().snapshot(BoxHeap.layout(count: n, screens: [screen], scale: 1), scale: 1, frame: screen) {
        for p in stride(from: 0, to: px.count, by: 4) { px.swapAt(p, p + 2) }   // BGRA -> RGBA
        if let img = PixelArt.makeImage(px, width: 1440, height: 900) {
            try? NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])?
                .write(to: URL(fileURLWithPath: CommandLine.arguments[i + 1]))
        }
    }
    exit(0)
}

// Dev helper: `Oneko --export-icon out.png` writes the menu bar icon (2×) for inspection.
if let i = CommandLine.arguments.firstIndex(of: "--export-icon"), i + 1 < CommandLine.arguments.count {
    let icon = sprites.menuBarIcon()
    let rep = icon.representations.compactMap { $0 as? NSBitmapImageRep }.max { $0.pixelsWide < $1.pixelsWide }
    try? rep?.representation(using: .png, properties: [:])?
        .write(to: URL(fileURLWithPath: CommandLine.arguments[i + 1]))
    exit(0)
}

// Dev helper: `Oneko --export-art out.png` draws the toys, overlays and coats, 6× size.
if let i = CommandLine.arguments.firstIndex(of: "--export-art"), i + 1 < CommandLine.arguments.count {
    let z = 6
    let ctx = CGContext(data: nil, width: 330 * z, height: 72 * z, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpaceCreateDeviceRGB(),
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.interpolationQuality = .none
    ctx.setFillColor(CGColor(red: 0.55, green: 0.7, blue: 0.85, alpha: 1))
    ctx.fill(CGRect(x: 0, y: 0, width: 330 * z, height: 72 * z))
    func draw(_ img: CGImage?, _ x: Int, _ y: Int, _ w: Int, _ h: Int) {
        guard let img else { return }
        ctx.draw(img, in: CGRect(x: x * z, y: y * z, width: w * z, height: h * z))
    }
    // Row 1: box, cat in box (back, sleeping cat, front), anger, heart, bone
    draw(PixelArt.box.image, 2, 38, 32, 32)
    draw(PixelArt.boxBack.image, 38, 38, 32, 32)
    draw(sprites.image(for: .sleeping, frame: 0), 38, 42, 32, 32)
    draw(PixelArt.boxFront.image, 38, 38, 32, 32)
    draw(sprites.image(for: .idle, frame: 0), 74, 38, 32, 32)
    draw(PixelArt.anger.image, 74 + 21, 38 + 23, 13, 13)
    draw(PixelArt.clip.image, 74 + 16 + 1 - 3, 38 + 16 + 16 - 5, 7, 11)   // clipped cat (y-up: centre + 0.5S)
    draw(PixelArt.boxClosed.image, 150, 30, 32, 32)
    draw(PixelArt.clip.image, 150 + 16 - 3, 30 + 16 + 8 + 3 - 5, 7, 11)       // clipped box
    draw(PixelArt.heart.image, 112, 50, 7, 6)
    draw(PixelArt.bone.image, 124, 50, 16, 7)
    draw(PixelArt.eating.image, 144, 50, PixelArt.eating.width, PixelArt.eating.height)
    // Hats on cats (on the crown of each frame), yarn, laser dot.
    for (i, hat) in [Hat.santa, .witch, .party].enumerated() {
        let x0 = 150 + i * 40, y0 = 38
        let pose: SpriteName = i == 1 ? .E : .idle
        draw(sprites.image(for: pose, frame: 0), x0, y0, 32, 32)
        let f = SpriteSheet.hatFit(pose, frame: 0)
        draw(hat.art.image, x0 + Int(f.x) - hat.art.width / 2, y0 + 32 - Int(f.y), hat.art.width, hat.art.height)
    }
    draw(PixelArt.yarn.image, 280, 44, 12, 12)
    draw(PixelArt.laserDot.image, 300, 48, 6, 6)
    // Row 2: every coat
    let painted = [CoatPattern.tabby, .patches, .tortie, .point, .galaxy].map { p -> Skin in
        let (o, f, a, a2) = p.suggested
        return Skin(id: Skin.paintedID, title: "", outline: o, fill: f, accent: a, pattern: p, accent2: a2)
    }
    for (n, skin) in (Skin.all + painted).enumerated() {
        draw(sprites.recolored(skin).image(for: .idle, frame: 0), 2 + n * 27, 2, 32, 32)
    }
    let out = NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])
    try? out?.write(to: URL(fileURLWithPath: CommandLine.arguments[i + 1]))
    exit(0)
}

// Dev helper: `Oneko --export-about out.png` renders the About window.
if let i = CommandLine.arguments.firstIndex(of: "--export-about"), i + 1 < CommandLine.arguments.count {
    _ = NSApplication.shared
    NSApp.appearance = NSAppearance(named: .aqua)
    let w = AboutWindow(icon: sprites.image(for: .idle, frame: 0))
    if let v = w.contentView {
        v.layoutSubtreeIfNeeded()
        if let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) {
            v.cacheDisplay(in: v.bounds, to: rep)
            let img = NSImage(size: v.bounds.size)
            img.lockFocus()
            NSColor(white: 0.93, alpha: 1).setFill()
            NSRect(origin: .zero, size: v.bounds.size).fill()
            rep.draw(in: NSRect(origin: .zero, size: v.bounds.size))
            img.unlockFocus()
            if let tiff = img.tiffRepresentation, let out = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
                try? out.write(to: URL(fileURLWithPath: CommandLine.arguments[i + 1]))
            }
        }
        print("about size:", v.bounds.size)
    }
    exit(0)
}

// Dev helper: `Oneko --export-hats dir` renders, through the real CatRig, every pose in a Santa
// hat (poses.png) and every hat on the sitting cat (hats.png), 4×.
if let i = CommandLine.arguments.firstIndex(of: "--export-hats"), i + 1 < CommandLine.arguments.count {
    let dir = CommandLine.arguments[i + 1], z = 4, cell = 48
    func sheet(_ items: [(SpriteName, Int, Hat)], cols: Int, to name: String) {
        let rows = (items.count + cols - 1) / cols
        let ctx = CGContext(data: nil, width: cols * cell * z, height: rows * cell * z, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.interpolationQuality = .none
        ctx.setFillColor(CGColor(red: 0.93, green: 0.94, blue: 0.96, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: ctx.width, height: ctx.height))
        for (n, (s, f, hat)) in items.enumerated() {
            let rig = CatRig()
            rig.setScale(z)
            rig.setHat(hat.art)
            rig.render(CatPose(sprite: s, frame: f, center: .zero, angle: 0, squash: 1, angry: false, inBox: false, carryingBone: false),
                       image: sprites.image(for: s, frame: f))
            ctx.saveGState()
            ctx.translateBy(x: CGFloat((n % cols) * cell * z) + CGFloat(cell * z) / 2 - rig.side / 2,
                            y: CGFloat(ctx.height - (n / cols + 1) * cell * z) + CGFloat(cell * z) / 2 - rig.side / 2 - CGFloat(4 * z))
            rig.layer.render(in: ctx)
            ctx.restoreGState()
        }
        try? NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])?
            .write(to: URL(fileURLWithPath: dir + "/" + name))
    }
    sheet(SpriteName.allCases.flatMap { s in s.frames.indices.map { (s, $0, Hat.santa) } }, cols: 8, to: "poses.png")
    sheet(Hat.allCases.map { (SpriteName.idle, 0, $0) }, cols: 9, to: "hats.png")
    exit(0)
}

// Dev helper: `Oneko --export-coats dir` renders every coat pattern in a few poses
// (coats.png) and the coat painter (painter.png, light mode).
if let i = CommandLine.arguments.firstIndex(of: "--export-coats"), i + 1 < CommandLine.arguments.count {
    _ = NSApplication.shared
    let dir = CommandLine.arguments[i + 1]
    let poses: [(SpriteName, Int)] = [(.idle, 0), (.E, 0), (.E, 1), (.S, 0), (.N, 0), (.sleeping, 0), (.alert, 0), (.scratchSelf, 0)]
    let z = 4, rows = CoatPattern.allCases
    let ctx = CGContext(data: nil, width: poses.count * 34 * z, height: rows.count * 34 * z, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.interpolationQuality = .none
    ctx.setFillColor(CGColor(red: 0.16, green: 0.16, blue: 0.18, alpha: 1))
    ctx.fill(CGRect(x: 0, y: 0, width: ctx.width, height: ctx.height))
    for (r, p) in rows.enumerated() {
        let (o, f, a, a2) = p.suggested
        let sheet = sprites.recolored(Skin(id: Skin.paintedID, title: "", outline: o, fill: f, accent: a, pattern: p, accent2: a2,
                                           shade: p == .tabby || p == .spots))
        for (c, pose) in poses.enumerated() {
            guard let img = sheet.image(for: pose.0, frame: pose.1) else { continue }
            ctx.draw(img, in: CGRect(x: (c * 34 + 1) * z, y: ctx.height - (r + 1) * 34 * z + z, width: 32 * z, height: 32 * z))
        }
    }
    let png = NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])
    try? png?.write(to: URL(fileURLWithPath: dir + "/coats.png"))

    NSApp.appearance = NSAppearance(named: .aqua)
    let delegate = AppDelegate(sprites: sprites)
    let (o, f, a, a2) = CoatPattern.patches.suggested
    let start = Skin(id: Skin.paintedID, title: "My Coat", outline: o, fill: f, accent: a, pattern: .patches, accent2: a2)
    let painter = CoatPainter(base: sprites, settings: delegate.settings, start: start)
    if let v = painter.contentView {
        v.layoutSubtreeIfNeeded()
        if let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) {
            v.cacheDisplay(in: v.bounds, to: rep)
            let img = NSImage(size: v.bounds.size)
            img.lockFocus()
            NSColor(white: 0.93, alpha: 1).setFill()
            NSRect(origin: .zero, size: v.bounds.size).fill()
            rep.draw(in: NSRect(origin: .zero, size: v.bounds.size))
            img.unlockFocus()
            if let tiff = img.tiffRepresentation, let out = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
                try? out.write(to: URL(fileURLWithPath: dir + "/painter.png"))
            }
        }
        print("painter size:", v.bounds.size)
    }
    exit(0)
}

// Dev helper: `Oneko --export-howto dir` renders the How to Play window (light mode).
if let i = CommandLine.arguments.firstIndex(of: "--export-howto"), i + 1 < CommandLine.arguments.count {
    _ = NSApplication.shared
    let delegate = AppDelegate(sprites: sprites)
    for dark in [false] {
        NSApp.appearance = NSAppearance(named: .aqua)
        let w = WelcomeWindow(app: delegate, sprites: sprites, hat: Hat.mitre.art)
        guard let v = w.contentView else { continue }
        v.layoutSubtreeIfNeeded()
        guard let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { continue }
        v.cacheDisplay(in: v.bounds, to: rep)
        let img = NSImage(size: v.bounds.size)
        img.lockFocus()
        (dark ? NSColor(white: 0.16, alpha: 1) : NSColor(white: 0.93, alpha: 1)).setFill()
        NSRect(origin: .zero, size: v.bounds.size).fill()
        rep.draw(in: NSRect(origin: .zero, size: v.bounds.size))
        // cacheDisplay skips the stage's layers (the cat): draw them in place.
        if let stage = v.subviews.flatMap({ $0.subviews }).first(where: { $0 is HowToStage }), let c = NSGraphicsContext.current?.cgContext {
            let o = stage.convert(NSPoint.zero, to: v)
            c.saveGState(); c.translateBy(x: o.x, y: o.y); c.interpolationQuality = .none
            stage.layer?.render(in: c)
            c.restoreGState()
        }
        img.unlockFocus()
        if let tiff = img.tiffRepresentation, let out = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
            try? out.write(to: URL(fileURLWithPath: CommandLine.arguments[i + 1] + "/howto-\(dark ? "dark" : "light").png"))
        }
    }
    exit(0)
}

// Dev helper: `Oneko --export-settings dir` renders every Settings tab (light mode).
if let i = CommandLine.arguments.firstIndex(of: "--export-settings"), i + 1 < CommandLine.arguments.count {
    _ = NSApplication.shared
    NSApp.appearance = NSAppearance(named: .aqua)
    let delegate = AppDelegate(sprites: sprites)
    let pages: [SettingsPage] = [GeneralPage(), CatsPage(), NapsPage(), ToysPage(), SoundsPage(), TouchBarPage(), StatsPage()]
    for (n, p) in pages.enumerated() {
        p.app = delegate
        let v = p.view
        p.refresh()
        v.setFrameSize(v.fittingSize)
        v.layoutSubtreeIfNeeded()
        guard let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { continue }
        v.cacheDisplay(in: v.bounds, to: rep)
        let img = NSImage(size: v.bounds.size)
        img.lockFocus()
        NSColor(white: 0.93, alpha: 1).setFill()
        NSRect(origin: .zero, size: v.bounds.size).fill()
        rep.draw(in: NSRect(origin: .zero, size: v.bounds.size))
        img.unlockFocus()
        if let tiff = img.tiffRepresentation, let out = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
            try? out.write(to: URL(fileURLWithPath: CommandLine.arguments[i + 1] + "/settings_\(n)_\(p.title ?? "").png"))
        }
        print(p.title ?? "", v.bounds.size)
    }
    exit(0)
}

// Dev helper: `Oneko --snapshot-weather rain out.png` shows the real weather window on the main
// display for 5 seconds and captures it (its own window: no screen-recording permission needed).
if let i = CommandLine.arguments.firstIndex(of: "--snapshot-weather"), i + 2 < CommandLine.arguments.count,
   let weather = SeasonOverlay.Weather(rawValue: CommandLine.arguments[i + 1]), let screen = NSScreen.main {
    _ = NSApplication.shared
    NSApp.setActivationPolicy(.accessory)
    let w = SeasonWindow(frame: screen.frame, weather: weather)
    if weather == .thunder { DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { w.strike() } }
    RunLoop.main.run(until: Date().addingTimeInterval(5))
    if let img = CGWindowListCreateImage(.null, .optionIncludingWindow, CGWindowID(w.windowNumber), [.boundsIgnoreFraming, .nominalResolution]),
       let png = NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:]) {
        try? png.write(to: URL(fileURLWithPath: CommandLine.arguments[i + 2]))
        print("captured", img.width, "x", img.height)
    } else { print("capture failed") }
    exit(0)
}

// Dev helper: `Oneko --export-banner out.png` draws the 1280×640 banner (social preview).
if let i = CommandLine.arguments.firstIndex(of: "--export-banner"), i + 1 < CommandLine.arguments.count {
    if let img = AppIcon.banner(sprites: sprites, title: "Oneko", subtitle: "cat follow mouse (real)"),
       let png = NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:]) {
        try? png.write(to: URL(fileURLWithPath: CommandLine.arguments[i + 1]))
    }
    exit(0)
}

// Dev helper: `Oneko --export-iconset Dir.iconset` draws the app icon (AppIcon.swift) at every size.
if let i = CommandLine.arguments.firstIndex(of: "--export-iconset"), i + 1 < CommandLine.arguments.count {
    let dir = CommandLine.arguments[i + 1]
    try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    for (name, px) in [("16x16", 16), ("16x16@2x", 32), ("32x32", 32), ("32x32@2x", 64), ("128x128", 128),
                       ("128x128@2x", 256), ("256x256", 256), ("256x256@2x", 512), ("512x512", 512), ("512x512@2x", 1024)] {
        if let img = AppIcon.image(sprites: sprites, px: px), let png = NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:]) {
            try? png.write(to: URL(fileURLWithPath: "\(dir)/icon_\(name).png"))
        }
    }
    exit(0)
}

// Dev helper: `Oneko --render-demo <dir>` renders the README demo video frames + audio.
if let i = CommandLine.arguments.firstIndex(of: "--render-demo"), i + 1 < CommandLine.arguments.count {
    _ = NSApplication.shared
    NSApp.appearance = NSAppearance(named: .aqua)
    DemoRenderer(sprites: sprites, dir: CommandLine.arguments[i + 1])?.render()
    exit(0)
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)   // menu bar only, no Dock icon
let delegate = AppDelegate(sprites: sprites)
app.delegate = delegate
app.run()

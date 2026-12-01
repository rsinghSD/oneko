import AppKit

/// Weather falling from the top of the screen, on the desktop behind your windows: your real
/// weather right now (rain, a thunderstorm, sun, snow), the season's (snow in winter, leaves
/// in autumn), or one you picked. Drawn by a Core Animation emitter (the window server does
/// the work, so it costs Oneko next to nothing).
final class SeasonOverlay {
    enum Weather: String, CaseIterable {
        case snow, leaves, rain, thunder, sunny
        var title: String {
            switch self {
            case .snow: return "Snow"
            case .leaves: return "Falling Leaves"
            case .rain: return "Rain"
            case .thunder: return "Thunderstorm"
            case .sunny: return "Sunny"
            }
        }
    }

    /// The setting → what's falling now. "live": your local weather (nil until it's known,
    /// and under clouds or a clear night sky); "auto": by the date; "off"; or a weather by name.
    static func weather(_ setting: String, date: Date = Date(), live: Weather? = nil) -> Weather? {
        switch setting {
        case "off": return nil
        case "live": return live
        case "auto":
            switch Calendar.current.component(.month, from: date) {
            case 12, 1, 2: return .snow
            case 10, 11: return .leaves
            default: return nil
            }
        default: return Weather(rawValue: setting)
        }
    }

    private var weather: Weather
    /// One overlay per display (a list: CGRect isn't hashable before macOS 15).
    private var windows: [(frame: CGRect, window: SeasonWindow)] = []
    private var lightning: Timer?

    /// `thunder`: plays the rumble (the app's sounds, so it follows the sound setting).
    init(_ weather: Weather, thunder: @escaping () -> Void = {}) {
        self.weather = weather
        if weather == .thunder {   // a flash now and then (about every 12 s), the rumble a moment later
            let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
                guard let self, Dice.roll(12) == 0,
                      let w = self.windows.filter({ $0.window.isVisible }).randomElement()?.window else { return }
                w.strike()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4 + Double(Dice.roll(20)) / 10, execute: thunder)
            }
            RunLoop.main.add(t, forMode: .common)
            lightning = t
        }
    }

    var current: Weather { weather }

    /// Displays to cover, and displays to skip (running something full screen).
    func update(screens: [CGRect], hidden: [CGRect]) {
        // One overlay per display, rebuilt when displays change.
        for (f, w) in windows where !screens.contains(f) { w.orderOut(nil); w.close() }
        windows.removeAll { !screens.contains($0.frame) }
        for f in screens where !windows.contains(where: { $0.frame == f }) {
            windows.append((f, SeasonWindow(frame: f, weather: weather)))
        }
        for (f, w) in windows {
            let hide = hidden.contains(f)
            if hide { if w.isVisible { w.orderOut(nil) } } else if !w.isVisible { w.orderFrontRegardless() }
        }
    }

    func stop() {
        lightning?.invalidate()
        lightning = nil
        for (_, w) in windows { w.orderOut(nil); w.close() }
        windows = []
    }
}

/// Your weather right now: the rough location your IP address gives (ipwho.is), then the
/// current weather there (Open-Meteo). No account, no key and no location permission. Asked
/// every 30 minutes while live weather is on (the location every 6 hours).
final class LiveWeather {
    static let shared = LiveWeather()

    /// What it's doing outside (nil: not known yet, cloudy or foggy, or a clear night).
    private(set) var current: SeasonOverlay.Weather?
    private var checked: Date?
    private var located: (lat: Double, lon: Double, at: Date)?
    private var busy = false
    private var failed = false

    /// WMO weather code (as Open-Meteo reports it) → what falls.
    static func weather(code: Int, isDay: Bool) -> SeasonOverlay.Weather? {
        switch code {
        case 95...99: return .thunder                  // thunderstorm (with or without hail)
        case 51...67, 80...82: return .rain            // drizzle, rain, freezing rain, showers
        case 71...77, 85, 86: return .snow             // snow, snow grains, snow showers
        case 0, 1: return isDay ? .sunny : nil         // clear, mainly clear
        default: return nil                            // clouds, fog
        }
    }

    /// Ask again if it's been a while (every 30 minutes; 5 after a failure).
    func refreshIfDue() {
        guard !busy else { return }
        if let c = checked, Date().timeIntervalSince(c) < (failed ? 300 : 1800) { return }
        busy = true
        checked = Date()
        locate { [weak self] loc in
            guard let self else { return }
            guard let loc else { self.finish(nil); return }
            var c = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
            c.queryItems = [URLQueryItem(name: "latitude", value: String(format: "%.2f", loc.lat)),
                            URLQueryItem(name: "longitude", value: String(format: "%.2f", loc.lon)),
                            URLQueryItem(name: "current", value: "weather_code,is_day")]
            Self.get(c.url!) { j in
                guard let now = j?["current"] as? [String: Any], let code = (now["weather_code"] as? NSNumber)?.intValue
                else { self.finish(nil); return }
                self.finish(Self.weather(code: code, isDay: (now["is_day"] as? NSNumber)?.intValue != 0))
            }
        }
    }

    private func finish(_ w: SeasonOverlay.Weather??) {
        busy = false
        if let w { current = w; failed = false } else { failed = true }   // offline: keep the last weather
    }

    /// Where you roughly are (the city your IP address is registered to).
    private func locate(_ done: @escaping ((lat: Double, lon: Double)?) -> Void) {
        if let l = located, Date().timeIntervalSince(l.at) < 6 * 3600 { done((l.lat, l.lon)); return }
        Self.get(URL(string: "https://ipwho.is/")!) { [weak self] j in
            guard let j, (j["success"] as? Bool) != false,
                  let lat = (j["latitude"] as? NSNumber)?.doubleValue, let lon = (j["longitude"] as? NSNumber)?.doubleValue
            else { done(nil); return }
            self?.located = (lat, lon, Date())
            done((lat, lon))
        }
    }

    /// A JSON object from `url`, on the main thread (nil if it didn't come).
    private static func get(_ url: URL, _ done: @escaping ([String: Any]?) -> Void) {
        var req = URLRequest(url: url, timeoutInterval: 15)
        req.setValue("Oneko", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: req) { data, _, _ in
            let j = data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
            DispatchQueue.main.async { done(j) }
        }.resume()
    }
}

/// A full-display, click-through overlay with the emitter (and, in a storm, the lightning).
final class SeasonWindow: NSPanel {
    private let emitter = CAEmitterLayer()
    /// A one-off burst over the whole display when the weather starts, so it doesn't begin empty.
    private let prefill = CAEmitterLayer()
    private static let prefillSeconds: CFTimeInterval = 0.15
    private let flash = CALayer()
    private let bolt = CALayer()

    init(frame: CGRect, weather: SeasonOverlay.Weather) {
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        // On the desktop, just above its icons: behind every app window (and every cat), so
        // the weather never falls over what you're working on.
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        let view = NSView(frame: CGRect(origin: .zero, size: frame.size))
        view.wantsLayer = true
        view.layer?.addSublayer(emitter)
        contentView = view
        setFrame(frame, display: false)

        emitter.frame = view.bounds
        emitter.emitterShape = .line
        emitter.emitterPosition = CGPoint(x: frame.width / 2, y: frame.height + 10)
        emitter.emitterSize = CGSize(width: frame.width, height: 1)
        emitter.renderMode = .unordered
        let scale = NSScreen.screens.first { $0.frame == frame }?.backingScaleFactor ?? 2
        emitter.contentsScale = scale
        let h = Float(frame.height)
        switch weather {
        case .snow: emitter.emitterCells = Self.flakes(height: h)
        case .leaves: emitter.emitterCells = Self.leaves(height: h)
        case .rain, .thunder:
            view.layer?.addSublayer(Self.rainCurtain(size: frame.size, heavy: weather == .thunder))
        case .sunny:
            // Glints of sunlight drifting down from the top, not falling.
            emitter.emitterPosition = CGPoint(x: frame.width / 2, y: frame.height - 40)
            emitter.emitterSize = CGSize(width: frame.width, height: 80)
            emitter.emitterShape = .rectangle
            emitter.emitterCells = [Self.glint()]
        }
        // Start with a sky that's already going: a second emitter covering the whole display
        // gives one quick burst (about a screen's worth of what's falling, at random heights)
        // when the weather starts, then stops; the top emitter keeps it going from there.
        // (Shifting the emitter's beginTime into the past doesn't pre-fill it.)
        let fill: [CAEmitterCell]
        let fallTime: Float   // seconds to fall the height of the display
        switch weather {
        case .snow: fill = Self.flakes(height: h); fallTime = h / 45
        case .leaves: fill = Self.leaves(height: h); fallTime = h / 46
        case .rain, .thunder, .sunny: fill = []; fallTime = 0   // rain starts full by itself
        }
        if !fill.isEmpty {
            // Each burst cell emits for a moment only (timed by Core Animation itself, so a busy
            // app can't stretch it), about half a screen's worth: it fills in from there.
            for c in fill {
                c.birthRate *= fallTime * 0.5 / Float(Self.prefillSeconds)
                c.duration = Self.prefillSeconds
            }
            prefill.frame = view.bounds
            prefill.emitterShape = .rectangle
            prefill.emitterPosition = CGPoint(x: frame.width / 2, y: frame.height / 2)
            prefill.emitterSize = frame.size
            prefill.renderMode = .unordered
            prefill.contentsScale = scale
            prefill.emitterCells = fill
            view.layer?.insertSublayer(prefill, below: emitter)
        }

        // Snow and leaves sway left and right as they fall. A particle can't sway by itself, so
        // they're split into groups (snow: one per flake size), each in its own layer drifting
        // slowly from side to side at its own pace (wider than the display, so no edge shows).
        if weather == .snow || weather == .leaves, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,
           let top = emitter.emitterCells, let burst = prefill.emitterCells, top.count == burst.count {
            let groups = weather == .snow ? 3 : 2
            let amp: CGFloat = weather == .snow ? 34 : 22
            for g in 0..<groups {
                let pick = { (cells: [CAEmitterCell]) in cells.indices.filter { $0 % groups == g }.map { cells[$0] } }
                let box = CALayer()
                box.frame = view.bounds
                for (cells, isTop) in [(pick(top), true), (pick(burst), false)] {
                    let e = CAEmitterLayer()
                    e.frame = box.bounds
                    e.renderMode = .unordered
                    e.contentsScale = scale
                    e.emitterShape = isTop ? .line : .rectangle
                    e.emitterPosition = CGPoint(x: frame.width / 2, y: isTop ? frame.height + 10 : frame.height / 2)
                    e.emitterSize = CGSize(width: frame.width + 2 * amp, height: isTop ? 1 : frame.height)
                    e.emitterCells = cells
                    box.addSublayer(e)
                }
                let sway = CABasicAnimation(keyPath: "position.x")
                let x = box.position.x
                let a = amp * (1 - CGFloat(g) * 0.25)
                sway.fromValue = x - a
                sway.toValue = x + a
                sway.duration = [3.6, 4.7, 5.9][g]                // a pace of its own
                sway.timeOffset = [0, 1.3, 2.9][g]
                sway.autoreverses = true
                sway.repeatCount = .infinity
                sway.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                box.add(sway, forKey: "sway")
                view.layer?.insertSublayer(box, below: emitter)
            }
            emitter.emitterCells = nil
            prefill.emitterCells = nil
        }

        if weather == .thunder {
            flash.frame = view.bounds
            flash.backgroundColor = CGColor(red: 0.85, green: 0.9, blue: 1, alpha: 1)
            flash.opacity = 0
            view.layer?.addSublayer(flash)
            bolt.frame = view.bounds   // a new bolt is drawn for every strike
            bolt.magnificationFilter = .nearest
            bolt.opacity = 0
            view.layer?.addSublayer(bolt)
        }
        orderFrontRegardless()
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// Lightning: a jagged bolt from the top of the display to the bottom, with forks, and a
    /// faint double flicker of the sky (just the bolt with Reduce Motion on).
    func strike() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        bolt.contents = Self.boltImage(width: frame.width, height: frame.height, seed: Dice.roll(1_000_000))
        CATransaction.commit()
        func flicker(_ peak: Float) -> CAKeyframeAnimation {
            let a = CAKeyframeAnimation(keyPath: "opacity")
            a.values = [0, peak, 0, peak * 0.7, 0]
            a.keyTimes = [0, 0.1, 0.3, 0.45, 1]
            a.duration = 0.6
            return a
        }
        bolt.add(flicker(1), forKey: "strike")
        if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { flash.add(flicker(0.1), forKey: "strike") }
    }

    // MARK: - Art

    private static func image(_ rows: [String], _ palette: [Character: RGBA]) -> CGImage {
        PixelArt.fromRows(rows, palette: palette).image
    }

    /// A lightning bolt as pixel art on a 3 pt grid: a jagged walk down the whole display
    /// with a few forks, a white core, a warm glow and a faint blue halo.
    static func boltImage(width w: CGFloat, height h: CGFloat, seed: Int) -> CGImage {
        let g = 3, gw = max(1, Int(w) / g), gh = max(1, Int(h) / g)
        var rng = UInt64(truncatingIfNeeded: seed &* 2_654_435_761 &+ 1)
        func rnd() -> Double { rng = rng &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407; return Double(rng >> 11) / Double(1 << 53) }
        var core = Set<Int>()
        func line(_ a: (Int, Int), _ b: (Int, Int)) {   // Bresenham
            var (x, y) = a
            let dx = abs(b.0 - x), dy = -abs(b.1 - y), sx = x < b.0 ? 1 : -1, sy = y < b.1 ? 1 : -1
            var err = dx + dy
            while true {
                if x >= 0, y >= 0, x < gw, y < gh { core.insert(y * gw + x) }
                if x == b.0 && y == b.1 { break }
                let e2 = 2 * err
                if e2 >= dy { err += dy; x += sx }
                if e2 <= dx { err += dx; y += sy }
            }
        }
        func walk(from: (Int, Int), steps: Int?, lean: Int) {
            var p = from, n = 0
            while p.1 < gh && (steps == nil || n < steps!) {
                let q = (p.0 + Int((rnd() - 0.5) * 16) + lean, p.1 + 4 + Int(rnd() * 9))
                line(p, q)
                if steps == nil, rnd() < 0.25, p.1 > gh / 8 { walk(from: q, steps: 3 + Int(rnd() * 4), lean: rnd() < 0.5 ? -4 : 4) }
                p = q
                n += 1
            }
        }
        walk(from: (Int(Double(gw) * (0.15 + rnd() * 0.7)), 0), steps: nil, lean: 0)
        var px = [RGBA?](repeating: nil, count: gw * gh)
        let glow = RGBA(r: 255, g: 240, b: 160), halo = RGBA(r: 190, g: 205, b: 255, a: 90)
        for i in core {
            let x = i % gw, y = i / gw
            for dy in -2...2 {
                for dx in -2...2 {
                    let nx = x + dx, ny = y + dy
                    guard nx >= 0, ny >= 0, nx < gw, ny < gh else { continue }
                    let d = max(abs(dx), abs(dy))
                    if d == 1, px[ny * gw + nx] == nil || px[ny * gw + nx] == halo { px[ny * gw + nx] = glow }
                    if d == 2, px[ny * gw + nx] == nil { px[ny * gw + nx] = halo }
                }
            }
        }
        for i in core { px[i] = RGBA(r: 255, g: 255, b: 255) }
        return Art(width: gw, height: gh, pixels: px).image
    }

    /// Snowflakes: little crystals in three sizes with a pale-blue edge (so they show on a
    /// light wallpaper too), falling slowly all the way down, turning as they go.
    private static func flakes(height h: Float) -> [CAEmitterCell] {
        let core = RGBA(r: 255, g: 255, b: 255), edge = RGBA(r: 140, g: 174, b: 224)
        let small = [" e ", "ewe", " e "]
        let mid = ["e e e", " ewe ", "ewwwe", " ewe ", "e e e"]
        let big = ["   e   ", " e w e ", "  ewe  ", "ewwwwwe", "  ewe  ", " e w e ", "   e   "]
        return [(small, Float(5), CGFloat(34)), (mid, 2.5, 46), (big, 1, 58)].map { rows, rate, v in
            let c = CAEmitterCell()
            c.contents = image(rows, ["w": core, "e": edge])
            c.birthRate = rate
            c.velocity = v
            c.velocityRange = 8
            c.lifetime = (h + 30) / Float(v - 8)     // long enough for the slowest to reach the bottom
            c.emissionLongitude = -.pi / 2
            c.emissionRange = 0.12
            c.yAcceleration = -1   // barely there, but particles need some acceleration to move
            c.scale = 2
            c.scaleRange = 0.25
            c.spin = 0.3
            c.spinRange = 0.8
            c.magnificationFilter = CALayerContentsFilter.nearest.rawValue
            return c
        }
    }

    /// Rain: a curtain of drops, each its own little layer animated by the window server
    /// (no CPU), falling straight down at a steady pace over the whole width and splashing
    /// where it lands, at different depths on the lower part of the wallpaper. Every drop
    /// starts part-way through its fall, so the sky is full of rain from the first moment.
    static func rainCurtain(size: CGSize, heavy: Bool) -> CALayer {
        let curtain = CALayer()
        curtain.frame = CGRect(origin: .zero, size: size)
        let drop = image(["l", "b", "b", "b", "b", "w"], ["l": RGBA(r: 120, g: 150, b: 200, a: 110),
                                                        "b": RGBA(r: 127, g: 162, b: 216, a: 200),
                                                        "w": RGBA(r: 230, g: 240, b: 255, a: 240)])
        let splash = image(["w   w", " w w ", "w w w"], ["w": RGBA(r: 215, g: 232, b: 255, a: 230)])
        var rng = SystemRandomNumberGenerator()
        func r(_ a: CGFloat, _ b: CGFloat) -> CGFloat { CGFloat.random(in: a...b, using: &rng) }
        let count = Int((heavy ? 190 : 110) * max(1, size.width / 1500))
        let splashTime: CFTimeInterval = 0.22
        for _ in 0..<count {
            let x = r(0, size.width).rounded()
            let top = size.height + 14, land = r(0, size.height * 0.42).rounded()   // lower = closer
            let speed = r(heavy ? 820 : 680, heavy ? 1050 : 860)
            let fall = CFTimeInterval((top - land) / speed)
            let cycle = fall + splashTime + CFTimeInterval(r(0, 0.6))   // a short gap before the next drop
            let f = NSNumber(value: fall / cycle), g = NSNumber(value: (fall + splashTime) / cycle)
            let start = CFTimeInterval(r(0, CGFloat(cycle)))             // already part-way through
            func layer(_ img: CGImage, _ w: CGFloat, _ h: CGFloat) -> CALayer {
                let l = CALayer()
                l.contents = img
                l.magnificationFilter = .nearest
                l.bounds = CGRect(x: 0, y: 0, width: w, height: h)
                l.anchorPoint = CGPoint(x: 0.5, y: 0)
                l.position = CGPoint(x: x, y: land)
                l.opacity = 0
                l.actions = ["position": NSNull(), "opacity": NSNull()]
                curtain.addSublayer(l)
                return l
            }
            func loop(_ a: CAAnimation, on l: CALayer) {
                a.duration = cycle
                a.repeatCount = .infinity
                a.timeOffset = start
                l.add(a, forKey: "rain")
            }
            // The drop: falls, then is gone while it splashes.
            let d = layer(drop, 2, 12)
            let move = CAKeyframeAnimation(keyPath: "position.y")
            move.values = [top, land, land]
            move.keyTimes = [0, f, 1]
            let show = CAKeyframeAnimation(keyPath: "opacity")
            show.values = [1, 1, 0, 0]
            show.keyTimes = [0, f, f, 1]
            show.calculationMode = .discrete
            let dropAnim = CAAnimationGroup()
            dropAnim.animations = [move, show]
            loop(dropAnim, on: d)
            // The splash: pops up where it landed and fades.
            let s = layer(splash, 10, 6)
            let pop = CAKeyframeAnimation(keyPath: "opacity")
            pop.values = [0, 0, 1, 0, 0]
            pop.keyTimes = [0, f, f, g, 1]
            let grow = CAKeyframeAnimation(keyPath: "transform.scale")
            grow.values = [0.6, 0.6, 1.4, 1.4]
            grow.keyTimes = [0, f, g, 1]
            let splashAnim = CAAnimationGroup()
            splashAnim.animations = [pop, grow]
            loop(splashAnim, on: s)
        }
        return curtain
    }

    /// A glint of sunlight: a little warm sparkle that drifts and twinkles out.
    private static func glint() -> CAEmitterCell {
        let c = CAEmitterCell()
        c.contents = image([" y ", "ywy", " y "], ["y": RGBA(r: 255, g: 214, b: 110, a: 200), "w": RGBA(r: 255, g: 250, b: 225)])
        c.birthRate = 1.5
        c.lifetime = 9
        c.lifetimeRange = 3
        c.velocity = 10
        c.velocityRange = 6
        c.emissionLongitude = -.pi / 2 - 0.4
        c.emissionRange = 0.6
        c.scale = 1.6
        c.scaleRange = 0.6
        c.alphaSpeed = -0.11
        c.spin = 0.4
        c.spinRange = 0.8
        c.magnificationFilter = CALayerContentsFilter.nearest.rawValue
        return c
    }

    /// Autumn leaves in three shapes and four colours, falling mostly straight down and
    /// fluttering as they spin.
    private static func leaves(height h: Float) -> [CAEmitterCell] {
        let colors = [RGBA(r: 214, g: 98, b: 32), RGBA(r: 191, g: 54, b: 34), RGBA(r: 226, g: 162, b: 44), RGBA(r: 140, g: 82, b: 40)]
        let shapes = [
            [" l l ", "lllll", " lll ", "  s  "],   // maple-ish
            ["  ll", " lll", "llls", "ll  "],       // long
            [" ll ", "llll", " lll", "  s "],       // round
        ]
        var cells: [CAEmitterCell] = []
        for (i, col) in colors.enumerated() {
            for (j, rows) in shapes.enumerated() where (i + j) % 2 == 0 || j == 0 {
                let c = CAEmitterCell()
                c.contents = image(rows, ["l": col, "s": RGBA(r: 90, g: 56, b: 30)])
                c.birthRate = 0.5
                c.velocity = 46
                c.velocityRange = 12
                c.lifetime = (h + 30) / 34
                c.emissionLongitude = -.pi / 2
                c.emissionRange = 0.3
                c.xAcceleration = 7     // drifting left to right on the breeze
                c.yAcceleration = -1
                c.spinRange = 5
                c.scale = 2
                c.scaleRange = 0.4
                c.magnificationFilter = CALayerContentsFilter.nearest.rawValue
                cells.append(c)
            }
        }
        return cells
    }
}

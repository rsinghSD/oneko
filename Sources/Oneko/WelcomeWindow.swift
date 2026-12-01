import AppKit

/// "How to Play": shown once on first launch (and from the menu). A live cat on a little
/// stage and a checklist of things to try on it; each one ticks off when you've done it.
final class WelcomeWindow: NSPanel {
    /// Tip rows (also used by What's New).
    static let tips: [(symbol: String, title: String, text: String)] = [
        ("hand.point.up.left", "Pet", "Click the cat and a heart pops up."),
        ("cursorarrow.click.2", "Stay and wake", "Double-click and it sits down and sleeps right there. Double-click a sleeping cat to wake it up."),
        ("hand.draw", "Pick up and yeet", "Drag the cat around, then let go mid-swing to throw it."),
        ("paperclip", "Clip it", "Right-click to clip it in mid-air. Right-click again to let it drop."),
        ("menubar.rectangle", "Everything else", "Toys, more cats, coats and hats live in the menu bar (the little cat face) and in Settings."),
    ]

    struct Lesson {
        let id: String, symbol: String, title: String, how: String, hint: String
    }

    static let lessons: [Lesson] = [
        Lesson(id: "pet", symbol: "hand.point.up.left", title: "Pet", how: "Click the cat.", hint: "Click me!"),
        Lesson(id: "stay", symbol: "cursorarrow.click.2", title: "Make it stay", how: "Double-click it: it sits and sleeps.", hint: "Double-click me"),
        Lesson(id: "wake", symbol: "alarm", title: "Wake it up", how: "Double-click the sleeping cat.", hint: "Double-click me to wake me up"),
        Lesson(id: "throw", symbol: "hand.draw", title: "Pick up and yeet", how: "Drag it, and let go mid-swing.", hint: "Drag me and let go!"),
        Lesson(id: "clip", symbol: "paperclip", title: "Clip it", how: "Right-click it (again to let go).", hint: "Right-click me"),
        Lesson(id: "name", symbol: "character.cursor.ibeam", title: "Name it", how: "Option-click the cat.", hint: "Option-click me"),
        Lesson(id: "size", symbol: "arrow.up.left.and.arrow.down.right", title: "Pick a size", how: "Use the size buttons under the stage.", hint: "Try another size below"),
    ]

    var onClose: (() -> Void)?
    private weak var app: AppDelegate?
    private let stage: HowToStage
    private var rows: [String: (tick: NSImageView, row: NSStackView, label: NSTextField)] = [:]
    private let count = NSTextField(labelWithString: "")
    private let progress = NSProgressIndicator()
    private let size = NSSegmentedControl(labels: Settings.Size.allCases.map { $0.title.components(separatedBy: " ").first ?? "" },
                                          trackingMode: .selectOne, target: nil, action: nil)

    init(app: AppDelegate, sprites: SpriteSheet, hat: Art?) {
        self.app = app
        stage = HowToStage(sprites: sprites, hat: hat, scale: app.settings.size.rawValue)
        super.init(contentRect: NSRect(x: 0, y: 0, width: 700, height: 420),
                   styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isReleasedWhenClosed = false
        level = .floating

        size.target = self
        size.action = #selector(sizeChanged)
        size.selectedSegment = Settings.Size.allCases.firstIndex(of: app.settings.size) ?? 1
        let sizeLabel = NSTextField(labelWithString: "Size")
        sizeLabel.textColor = .secondaryLabelColor
        let sizeRow = NSStackView(views: [sizeLabel, size])
        let left = NSStackView(views: [stage, sizeRow])
        left.orientation = .vertical
        left.alignment = .centerX
        left.spacing = 10

        let title = NSTextField(labelWithString: "How to Play")
        title.font = .systemFont(ofSize: 20, weight: .bold)
        count.font = .systemFont(ofSize: 11)
        count.widthAnchor.constraint(equalToConstant: 270).isActive = true
        count.textColor = .secondaryLabelColor
        progress.isIndeterminate = false
        progress.minValue = 0
        progress.maxValue = Double(Self.lessons.count)
        progress.widthAnchor.constraint(equalToConstant: 270).isActive = true
        var views: [NSView] = []
        for l in Self.lessons {
            let tick = NSImageView()
            tick.symbolConfiguration = .init(pointSize: 16, weight: .regular)
            let icon = NSImageView()
            icon.image = NSImage(systemSymbolName: l.symbol, accessibilityDescription: nil)
                ?? NSImage(systemSymbolName: "pawprint", accessibilityDescription: nil)
            icon.contentTintColor = .controlAccentColor
            icon.widthAnchor.constraint(equalToConstant: 22).isActive = true
            let label = NSTextField(labelWithString: "")
            label.widthAnchor.constraint(equalToConstant: 220).isActive = true
            let row = NSStackView(views: [tick, icon, label])
            row.spacing = 8
            row.edgeInsets = NSEdgeInsets(top: 5, left: 8, bottom: 5, right: 8)
            row.wantsLayer = true
            row.layer?.cornerRadius = 8
            rows[l.id] = (tick, row, label)
            views.append(row)
        }
        let list = NSStackView(views: views)
        list.orientation = .vertical
        list.alignment = .leading
        list.spacing = 2
        let reset = NSButton(title: "Start Over", target: self, action: #selector(startOver))
        let go = NSButton(title: "Let's Play", target: nil, action: #selector(NSWindow.performClose(_:)))
        go.keyEquivalent = "\r"
        let buttons = NSStackView(views: [reset, go])
        let right = NSStackView(views: [title, count, progress, list, buttons])
        right.orientation = .vertical
        right.alignment = .leading
        right.spacing = 6
        right.setCustomSpacing(12, after: progress)
        right.setCustomSpacing(14, after: list)

        let root = NSStackView(views: [left, right])
        root.alignment = .top
        root.spacing = 24
        // Clear of the title bar (traffic lights) at the top, the same margin everywhere else.
        root.edgeInsets = NSEdgeInsets(top: 44, left: 28, bottom: 28, right: 28)
        contentView = root

        stage.onLesson = { [weak self] id in self?.done(id) }
        stage.onRename = { [weak self] in
            self?.app?.renameCat(0)
            self?.done("name")
        }
        refresh()   // fill in the texts first, so the window is measured at its real size
        root.layoutSubtreeIfNeeded()
        setContentSize(root.fittingSize)
    }

    private var doneIDs: Set<String> { Set(app?.settings.howToPlayDone ?? []) }

    private func done(_ id: String) {
        guard let app, !doneIDs.contains(id) else { return }
        // Waking only counts once it's been made to stay.
        if id == "wake" && !doneIDs.contains("stay") { return }
        app.settings.howToPlayDone.append(id)
        refresh()
    }

    @objc private func startOver() {
        app?.settings.howToPlayDone = []
        refresh()
    }

    @objc private func sizeChanged() {
        guard let app else { return }
        let s = Settings.Size.allCases[max(0, size.selectedSegment)]
        app.settings.size = s
        app.applySettings()
        app.settingsWindow?.refresh()
        stage.setScale(s.rawValue)
        done("size")
    }

    private func refresh() {
        let d = doneIDs
        let current = Self.lessons.first { !d.contains($0.id) }
        for l in Self.lessons {
            guard let r = rows[l.id] else { continue }
            let isDone = d.contains(l.id)
            r.tick.image = NSImage(systemSymbolName: isDone ? "checkmark.circle.fill" : "circle", accessibilityDescription: isDone ? "Done" : "To do")
            r.tick.contentTintColor = isDone ? .systemGreen : .tertiaryLabelColor
            let text = NSMutableAttributedString(string: l.title + "\n", attributes: [
                .font: NSFont.systemFont(ofSize: 13, weight: .semibold),
                .foregroundColor: isDone ? NSColor.secondaryLabelColor : NSColor.labelColor])
            text.append(NSAttributedString(string: l.how, attributes: [.font: NSFont.systemFont(ofSize: 11.5), .foregroundColor: NSColor.secondaryLabelColor]))
            r.label.attributedStringValue = text
            var bg: CGColor?
            effectiveAppearance.performAsCurrentDrawingAppearance {
                bg = l.id == current?.id ? NSColor.controlAccentColor.withAlphaComponent(0.15).cgColor : nil
            }
            r.row.layer?.backgroundColor = bg
        }
        let n = Self.lessons.filter { d.contains($0.id) }.count
        progress.doubleValue = Double(n)
        count.stringValue = n == Self.lessons.count ? "All done. You know everything!" : "\(n) of \(Self.lessons.count) done. Try each one on the cat."
        stage.hint = current?.hint
    }

    /// The coat and hat the stage cat wears (they follow your settings).
    func update(sprites: SpriteSheet, hat: Art?) { stage.update(sprites: sprites, hat: hat) }

    func present() {
        refresh()
        center()
        NSApp.activate(ignoringOtherApps: true)
        makeKeyAndOrderFront(nil)
        stage.start()
    }

    override func close() {
        stage.stop()
        super.close()
        onClose?()
    }

    static func tipRow(_ tip: (symbol: String, title: String, text: String)) -> NSView {
        let icon = NSImageView()
        icon.image = NSImage(systemSymbolName: tip.symbol, accessibilityDescription: tip.title)
            ?? NSImage(systemSymbolName: "pawprint", accessibilityDescription: tip.title)
        icon.symbolConfiguration = .init(pointSize: 17, weight: .regular)
        icon.contentTintColor = .controlAccentColor
        icon.widthAnchor.constraint(equalToConstant: 26).isActive = true

        let s = NSMutableAttributedString(string: tip.title + "\n", attributes: [
            .font: NSFont.systemFont(ofSize: 13, weight: .semibold), .foregroundColor: NSColor.labelColor])
        s.append(NSAttributedString(string: tip.text, attributes: [
            .font: NSFont.systemFont(ofSize: 12), .foregroundColor: NSColor.secondaryLabelColor]))
        let label = NSTextField(labelWithAttributedString: s)
        label.lineBreakMode = .byWordWrapping
        label.maximumNumberOfLines = 0
        label.preferredMaxLayoutWidth = 320
        label.widthAnchor.constraint(equalToConstant: 320).isActive = true

        let row = NSStackView(views: [icon, label])
        row.alignment = .top
        row.spacing = 10
        return row
    }

}

/// The How to Play stage: one cat in a little room, run by the same Playground as the
/// desktop cat (and drawn by the same CatRig), chasing your cursor while it's over the stage.
final class HowToStage: NSView {
    var onLesson: ((String) -> Void)?
    var onRename: (() -> Void)?
    var hint: String? { didSet { bubble.stringValue = hint ?? ""; bubble.isHidden = hint == nil } }

    private var play: Playground
    private let rig = CatRig()
    private var sprites: SpriteSheet
    private var cursor: CGPoint
    private var tick: Timer?
    private var frameTimer: Timer?
    private let bubble = NSTextField(labelWithString: "")
    private var wasStaying = false
    /// The top of the pretend Dock the cat stands on.
    private static let floorHeight: CGFloat = 50

    init(sprites: SpriteSheet, hat: Art?, scale: Int) {
        self.sprites = sprites
        let size = NSSize(width: 340, height: 270)
        cursor = CGPoint(x: size.width / 2, y: Self.floorHeight)
        play = Playground(position: CGPoint(x: size.width / 2, y: Self.floorHeight + 16 * CGFloat(scale)))
        super.init(frame: NSRect(origin: .zero, size: size))
        wantsLayer = true
        layer?.cornerRadius = 12
        layer?.masksToBounds = true
        widthAnchor.constraint(equalToConstant: size.width).isActive = true
        heightAnchor.constraint(equalToConstant: size.height).isActive = true
        layer?.addSublayer(Self.dock(width: size.width, sprites: sprites))
        layer?.addSublayer(rig.layer)
        play.spotWindows = false
        play.spotMenuBar = false
        play.spotDock = false
        play.random = { Dice.roll($0) }
        rig.setHat(hat)
        setScale(scale)
        bubble.font = .systemFont(ofSize: 12, weight: .medium)
        bubble.alignment = .center
        bubble.drawsBackground = true
        bubble.backgroundColor = .controlBackgroundColor
        bubble.wantsLayer = true
        bubble.layer?.cornerRadius = 8
        bubble.frame = NSRect(x: 40, y: size.height - 34, width: size.width - 80, height: 20)
        addSubview(bubble)
        updateColors()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateColors()
    }

    private func updateColors() {
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        layer?.backgroundColor = (dark ? NSColor(red: 0.16, green: 0.18, blue: 0.24, alpha: 1) : NSColor(red: 0.88, green: 0.93, blue: 0.98, alpha: 1)).cgColor
        if let dock = layer?.sublayers?.first(where: { $0.name == "dock" }) {
            dock.backgroundColor = NSColor(white: 1, alpha: dark ? 0.14 : 0.5).cgColor
            dock.borderColor = NSColor(white: 1, alpha: dark ? 0.22 : 0.7).cgColor
            dock.sublayers?.first { $0.name == "dot" }?.backgroundColor = (dark ? NSColor(white: 1, alpha: 0.8) : NSColor(white: 0, alpha: 0.6)).cgColor
        }
    }

    /// A pretend Dock along the bottom of the stage: a frosted bar of app tiles, Oneko's own
    /// (with its running dot) among them. The cat stands on its top edge.
    private static func dock(width: CGFloat, sprites: SpriteSheet) -> CALayer {
        let bar = CALayer()
        bar.name = "dock"
        bar.frame = CGRect(x: 8, y: 4, width: width - 16, height: floorHeight - 4)
        bar.cornerRadius = 12
        bar.borderWidth = 1
        let tiles: [(String?, NSColor)] = [
            ("folder.fill", NSColor(red: 0.25, green: 0.55, blue: 0.95, alpha: 1)),
            ("safari.fill", NSColor(red: 0.2, green: 0.7, blue: 0.95, alpha: 1)),
            ("envelope.fill", NSColor(red: 0.3, green: 0.6, blue: 1, alpha: 1)),
            (nil, .clear),                                                          // Oneko
            ("music.note", NSColor(red: 0.98, green: 0.3, blue: 0.4, alpha: 1)),
            ("message.fill", NSColor(red: 0.3, green: 0.8, blue: 0.4, alpha: 1)),
            ("gearshape.fill", NSColor(white: 0.55, alpha: 1)),
        ]
        let side: CGFloat = 32, gap: CGFloat = 8
        let total = CGFloat(tiles.count) * side + CGFloat(tiles.count - 1) * gap
        var x = (bar.bounds.width - total) / 2
        for (symbol, color) in tiles {
            let tile = CALayer()
            tile.frame = CGRect(x: x, y: 9, width: side, height: side)
            if let symbol {
                tile.backgroundColor = color.cgColor
                tile.cornerRadius = 8
                let glyph = CALayer()
                glyph.frame = tile.bounds.insetBy(dx: 7, dy: 7)
                glyph.contentsGravity = .resizeAspect
                let cfg = NSImage.SymbolConfiguration(pointSize: 15, weight: .semibold).applying(.init(paletteColors: [.white]))
                glyph.contents = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?.withSymbolConfiguration(cfg)
                tile.addSublayer(glyph)
            } else {
                // Oneko's own icon, a touch bigger (the real icon has its own margin), and running.
                tile.frame = tile.frame.insetBy(dx: -4, dy: -4)
                tile.contents = AppIcon.image(sprites: sprites, px: 128)
                tile.magnificationFilter = .linear
                let dot = CALayer()
                dot.name = "dot"
                dot.frame = CGRect(x: x + side / 2 - 2, y: 3, width: 4, height: 4)
                dot.cornerRadius = 2
                bar.addSublayer(dot)
            }
            bar.addSublayer(tile)
            x += side + gap
        }
        return bar
    }

    func setScale(_ s: Int) {
        play.setScale(s)
        rig.setScale(s)
        render()
    }

    func update(sprites: SpriteSheet, hat: Art?) {
        self.sprites = sprites
        rig.setHat(hat)
        render()
    }

    private var world: World {
        let f = CGRect(origin: .zero, size: bounds.size)
        var v = f
        v.origin.y = Self.floorHeight
        v.size.height -= Self.floorHeight
        return World(screens: [ScreenInfo(frame: f, visible: v)], windows: [], cursor: cursor)
    }

    func start() {
        guard tick == nil else { return }
        let t = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in self?.tick10() }
        let f = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in self?.physicsFrame() }
        RunLoop.main.add(t, forMode: .common)
        RunLoop.main.add(f, forMode: .common)
        tick = t
        frameTimer = f
        render()
    }

    func stop() {
        tick?.invalidate()
        frameTimer?.invalidate()
        tick = nil
        frameTimer = nil
    }

    private func tick10() {
        // Chase the cursor while it's over the stage (kept inside the room).
        if let w = window {
            let p = convert(w.mouseLocationOutsideOfEventStream, from: nil)
            if bounds.contains(p) { cursor = CGPoint(x: min(max(p.x, 20), bounds.width - 20), y: max(p.y, Self.floorHeight)) }
        }
        play.keepInside(0...bounds.width)
        play.tick10(world: world)
        afterChange()
    }

    private func physicsFrame() {
        guard play.needsPhysics else { return }
        var w = world
        w.cursor = cursor
        play.physics(dt: 1.0 / 60, world: w)
        afterChange()
    }

    private func afterChange() {
        for e in play.drainEvents() {
            switch e {
            case .heart: rig.popHeart(); onLesson?("pet")
            case .thrown: onLesson?("throw")
            case .woke: onLesson?("wake")
            default: break
            }
        }
        if case .staying = play.mode {
            onLesson?("stay")
            wasStaying = true
        } else if wasStaying, play.mode == .chasing {   // double-clicked awake
            wasStaying = false
            onLesson?("wake")
        }
        if case .pinned = play.mode { onLesson?("clip") }
        render()
    }

    private func render() {
        let pose = play.catPose
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        rig.render(pose, image: sprites.image(for: pose.sprite, frame: pose.frame))
        rig.layer.position = CGPoint(x: pose.center.x.rounded(), y: pose.center.y.rounded())
        CATransaction.commit()
    }

    // MARK: - Mouse (and the same steps for the self-test)

    /// Where the cat is now, in stage points.
    var catCenter: CGPoint { play.cat.position }

    func press(at p: CGPoint, time: Double, option: Bool = false) {
        guard play.catContains(p, slop: 4) else { return }
        if option { onRename?(); return }
        play.mouseDown(on: .cat, at: p, time: time)
        afterChange()
    }

    func drag(to p: CGPoint, time: Double) {
        play.mouseDragged(to: p, time: time)
        afterChange()
    }

    func release(at p: CGPoint, time: Double, clicks: Int) {
        play.mouseUp(at: p, time: time, clickCount: clicks)
        afterChange()
    }

    func secondaryClick(at p: CGPoint) {
        guard play.catContains(p, slop: 4) else { return }
        play.rightClick(.cat)
        afterChange()
    }

    /// Runs the stage for `seconds` without timers (self-test).
    func run(seconds: Double) {
        for i in 0..<Int(seconds * 60) {
            if i % 6 == 0 { play.tick10(world: world); afterChange() }
            physicsFrame()
        }
    }

    private func point(_ e: NSEvent) -> CGPoint { convert(e.locationInWindow, from: nil) }
    override func mouseDown(with event: NSEvent) { press(at: point(event), time: event.timestamp, option: event.modifierFlags.contains(.option)) }
    override func mouseDragged(with event: NSEvent) { drag(to: point(event), time: event.timestamp) }
    override func mouseUp(with event: NSEvent) { release(at: point(event), time: event.timestamp, clicks: event.clickCount) }
    override func rightMouseDown(with event: NSEvent) { secondaryClick(at: point(event)) }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// "What's New": shown once, on the first launch after an update (and from the menu).
final class WhatsNewWindow: NSPanel {
    /// The newest release first. Add an entry for every release.
    static let releases: [(version: String, items: [(symbol: String, title: String, text: String)])] = [
        ("0.8.0", [
            ("crown", "Hats that fit", "Hats now sit on the cat's head in every pose instead of floating on its ears, with an outline so they read on any coat. They show on the Touch Bar too."),
            ("calendar", "17 seasonal hats", "Party hat, Lunar New Year cap, heart boppers, jester hat for Carnival, bunny ears at Easter, an orange crown on Koningsdag, a Dutch flag, a flower crown, a little dove, a dad cap, the witch hat, a diya for Diwali, a Sint-Maarten lantern, a pilgrim hat, a mitre for Sinterklaas, the Santa hat and a crescent and star for Eid. Wear any of them all year under Settings › General › Hat."),
            ("cloud.rain", "Better weather", "Rain falls straight down and splashes, snow is real snowflakes that reach the bottom, leaves flutter down, and lightning strikes from the top of the screen to the bottom."),
            ("sparkles", "Animated coats", "Galaxy now twinkles, and there are four new moving coats: Nebula, Aurora, Meteor Shower and On Fire. Spotted is now Leopard, and Socks has proper white socks."),
            ("hand.point.up.left", "How to Play, for real", "Try everything on a live cat right in the How to Play window. Each trick ticks off as you do it."),
            ("trash", "Toolbox removed", "The Paint toolbox is gone, to keep Oneko simple."),
        ]),
        ("0.6.8", [
            ("paintpalette", "Coat patterns, redone", "Tabby, Spotted, Calico, Bicolour, Tortoiseshell, Tuxedo, Socks, Colourpoint and Galaxy. Markings now follow each cat's body, so stripes stay on its back and spots stay put while it runs."),
            ("square.and.arrow.down", "Save your coats", "Name a coat in Paint Your Coat and press Save. It joins the Coat menu, the other cats wear it when they take turns, and you can give it to any cat under Settings › Cats › Coats. Pick it in the painter again to change it or delete it."),
            ("wand.and.stars", "A better painter", "An animated preview, Suggest Colours for every pattern, a second accent for Calico and Galaxy, soft shading, and an Auto outline that stays visible on dark coats."),
        ]),
        ("0.6.5", [
            ("figure.climbing", "Off exploring", "Leave the mouse alone and a cat may climb up a window and stroll along its title bar, walk round the inside of a window's border, or run along the menu bar, scratching window edges on the way. Move the mouse and it comes running."),
            ("moon.zzz", "Less sleepy", "Cats nap less by default. Put one on a window, the Dock or the menu bar, or drop it inside a window, and it runs up and down there instead of dozing off. Pick how sleepy they are under Sleepiness in the menu bar menu."),
            ("dock.rectangle", "The Dock, your way", "Cats no longer get launched out of the Dock when they follow your cursor into it. They stand on top of it, or walk on the ground in front of it (Settings › Behavior)."),
            ("circle.grid.cross", "Cats bump into each other", "They don't walk through each other any more, and a cat you throw into another knocks it flying. Want it wilder? Settings › Cats › Bumping: Crazy, or Total Chaos (pinball)."),
            ("person.crop.square", "Names and sizes for each cat", "Name every cat, and give the first 10 their own size (1×, 2× or 3×) under Settings › Cats › Names and Sizes."),
            ("fork.knife", "Dinner's served", "Click a bowl (or Toys › Feed the Cats) and every cat comes to eat, hungry or not. A fish bobs over a cat while it eats, and the bowl is cleared away when they're done. The bone is a fish bone now, and catnip runs twice as fast."),
            ("wrench.and.screwdriver", "Fixes", "A real meow. Trips to the Touch Bar no longer leave a box on the desktop, cats lift out of the big box properly, and the Settings counts no longer lag behind."),
        ]),
        // 0.6.0 is the first release since 0.5.5, so it sums up 0.5.7 and 0.5.8 too (only the
        // newest entry is shown).
        ("0.6.0", [
            ("cloud.bolt.rain", "Your real weather", "Rain, thunderstorms (with thunder), snow or sunshine from where you are, falling behind your windows. Or pick seasonal weather, or none."),
            ("figure.2", "Every toy for every cat", "Any cat naps in any box, fetches any bone and chases any yarn. Up to 50 bones and balls of yarn, and up to a million boxes. Boxes stack."),
            ("heart.circle", "Cats play together", "They groom, play-fight and chase each other. The big box fits four, and they nap in it until you lift them out."),
            ("fork.knife", "Hungry cats", "Every 20–40 minutes they head for a food bowl. Click a bowl to fill it up."),
            ("tag", "Names and stats", "Hover a cat for its name and stats, and ⌥-click it to rename it. Oneko now checks for updates once a day."),
            ("gauge.with.dots.needle.67percent", "About ten times lighter", "Thousands of cats cost a fraction of the CPU, and cats no longer glitch where two displays meet."),
        ]),
        ("0.5.8", [
            ("figure.2", "Every toy for every cat", "The closest cat fetches a thrown bone, any cat chases the yarn, and the whole gang goes after the laser. Up to 50 bones and 50 balls of yarn."),
            ("fork.knife", "Food bowls", "Cats get hungry: click a bowl to fill it."),
            ("heart.circle", "Cats play together", "Cats sitting side by side groom each other, play-fight or chase each other. One big box fits four of them."),
            ("square.stack.3d.up", "Stack the boxes", "Boxes pile up on each other, and cats nap in them. Crowd cats nap in the box heap."),
            ("snowflake", "Names, stats and weather", "Hover a cat for its name and stats. Your real weather falls from the top of the screen: rain, thunder, snow or sun. Oneko now checks for updates once a day."),
        ]),
        ("0.5.7", [
            ("shippingbox", "Boxes for everyone", "Every cat naps in any free box, not just the first cat. One cat per box."),
            ("square.stack.3d.up", "Up to a million boxes", "Set how many under Settings › Toys. The first 50 are real boxes you can carry, throw and shut; the rest pile up in the corner of the screen."),
            ("dock.rectangle", "Dock bonk", "If your Dock hides itself, it bonks cats and toys into the air when it pops up. Turn it off under Settings › Behavior."),
            ("rectangle.bottomhalf.inset.filled", "Touch Bar trips for every cat", "Slam any cat down into the Touch Bar, and flick any cat on the bar back up to the desktop."),
            ("gauge.with.dots.needle.33percent", "Lighter", "Lots of cats cost less: idle ones skip the 60 fps work, and a sleeping crowd barely touches the graphics chip."),
        ]),
    ]

    static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
    }

    init(icon: CGImage?) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 420, height: 480),
                   styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isMovableByWindowBackground = true
        isReleasedWhenClosed = false
        level = .floating

        let image = NSImageView()
        if let icon { image.image = NSImage(cgImage: icon, size: NSSize(width: 64, height: 64)) }
        image.imageScaling = .scaleProportionallyUpOrDown
        image.widthAnchor.constraint(equalToConstant: 64).isActive = true
        image.heightAnchor.constraint(equalToConstant: 64).isActive = true

        let latest = Self.releases.first
        let title = NSTextField(labelWithString: "What's New in Oneko \(latest?.version ?? Self.currentVersion)")
        title.font = .systemFont(ofSize: 20, weight: .bold)
        let sub = NSTextField(labelWithString: "Oneko just got an update. Here's what changed.")
        sub.font = .systemFont(ofSize: 12)
        sub.textColor = .secondaryLabelColor

        let rows = NSStackView(views: (latest?.items ?? []).map(WelcomeWindow.tipRow))
        rows.orientation = .vertical
        rows.alignment = .leading
        rows.spacing = 12

        let go = NSButton(title: "Continue", target: nil, action: #selector(NSWindow.performClose(_:)))
        go.bezelStyle = .rounded
        go.keyEquivalent = "\r"
        go.controlSize = .large

        let stack = NSStackView(views: [image, title, sub, rows, go])
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 6
        stack.setCustomSpacing(18, after: sub)
        stack.setCustomSpacing(20, after: rows)
        stack.edgeInsets = NSEdgeInsets(top: 34, left: 28, bottom: 22, right: 28)
        contentView = stack
        setContentSize(stack.fittingSize)
    }

    func present() {
        center()
        NSApp.activate(ignoringOtherApps: true)
        makeKeyAndOrderFront(nil)
    }
}

/// A little bubble over a cat you're hovering: its name and stats ("Double-click to wake"
/// if it's asleep).
final class HintWindow: OverlayPanel {
    private let label = NSTextField(labelWithString: "Double-click to wake")
    private let bubble = NSView()

    override init() {
        super.init()
        level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        label.font = .systemFont(ofSize: 11, weight: .medium)
        label.textColor = .white
        label.alignment = .center
        bubble.wantsLayer = true
        bubble.layer?.backgroundColor = NSColor(white: 0.1, alpha: 0.85).cgColor
        bubble.layer?.cornerRadius = 9
        bubble.addSubview(label)
        mouseView.addSubview(bubble)
        setText("Double-click to wake")
    }

    func setText(_ text: String) {
        guard text != label.stringValue || bubble.frame.width == 0 else { return }
        label.stringValue = text
        label.sizeToFit()
        let size = NSSize(width: label.frame.width + 18, height: 20)
        bubble.frame = NSRect(origin: .zero, size: size)
        label.frame = NSRect(x: 9, y: (size.height - label.frame.height) / 2, width: label.frame.width, height: label.frame.height)
        setContentSize(size)
    }

    /// Centred just above `top` (global, y-up).
    func show(above top: CGPoint) {
        let o = NSPoint(x: (top.x - frame.width / 2).rounded(), y: (top.y + 4).rounded())
        if frame.origin != o { setFrameOrigin(o) }
        if !isVisible { orderFrontRegardless() }
    }
}

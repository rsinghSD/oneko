import Foundation

/// A hat the cats wear: seasonal (see `HatCalendar`) or picked in Settings. Every hat has a
/// 1 px dark outline so it reads as worn on any coat; its bottom-centre sits on the crown of
/// the head (`SpriteSheet.hatFit`).
enum Hat: String, CaseIterable {
    case party, lunar, valentine, jester, bunny, kingsday, liberation, flowers, dove, cap, witch, diwali, lantern, pilgrim, mitre, santa, eid

    var title: String {
        switch self {
        case .party: return "Party Hat"
        case .lunar: return "Lunar New Year Cap"
        case .valentine: return "Heart Boppers"
        case .jester: return "Jester Hat"
        case .bunny: return "Bunny Ears"
        case .kingsday: return "Orange Crown"
        case .liberation: return "Dutch Flag"
        case .flowers: return "Flower Crown"
        case .dove: return "Little Dove"
        case .cap: return "Dad Cap"
        case .witch: return "Witch Hat"
        case .lantern: return "Lantern"
        case .pilgrim: return "Pilgrim Hat"
        case .mitre: return "Mitre"
        case .santa: return "Santa Hat"
        case .diwali: return "Diya & Marigolds"
        case .eid: return "Crescent & Star"
        }
    }

    var art: Art { Self.arts[self]! }

    private static let arts: [Hat: Art] = {
        let R = RGBA(r: 214, g: 38, b: 46), r = RGBA(r: 160, g: 24, b: 36)
        let W = RGBA(r: 250, g: 250, b: 250), w = RGBA(r: 206, g: 210, b: 222)
        let Y = RGBA(r: 250, g: 204, b: 54), y = RGBA(r: 214, g: 150, b: 30)
        let G = RGBA(r: 56, g: 168, b: 76)
        let O = RGBA(r: 250, g: 128, b: 24), o = RGBA(r: 200, g: 86, b: 16)
        let B = RGBA(r: 52, g: 104, b: 210), b = RGBA(r: 30, g: 64, b: 150)
        let P = RGBA(r: 128, g: 62, b: 180), p = RGBA(r: 84, g: 36, b: 128)
        let N = RGBA(r: 150, g: 92, b: 50), n = RGBA(r: 104, g: 60, b: 32)
        let pink = RGBA(r: 255, g: 156, b: 190), K = RGBA(r: 54, g: 52, b: 60)
        return [
            .party: PixelArt.outlined([
                "    YY    ",
                "    YY    ",
                "    BB    ",
                "   PBBP   ",
                "   PPBB   ",
                "  BPPPBB  ",
                "  BBPPPB  ",
                " PBBBPPPP ",
                " PPBBBPPP ",
                "YYYYYYYYYY",
            ], ["Y": Y, "B": B, "P": RGBA(r: 240, g: 90, b: 170)]),
            .lunar: PixelArt.outlined([
                "     YY     ",
                "    YYYY    ",
                "   RRRRRR   ",
                "  RRRRRRRr  ",
                " RRRYRRYRRr ",
                " RRRRRRRRRr ",
                "YYYYYYYYYYYY",
                " yyyyyyyyyy ",
            ], ["R": R, "r": r, "Y": Y, "y": y]),
            .valentine: PixelArt.outlined([
                " RR RR   RR RR ",
                "RRWRRRR RRWRRRR",
                "RRRRRRR RRRRRRR",
                " RRRRR   RRRRR ",
                "  RRR     RRR  ",
                "   k       k   ",
                "   k       k   ",
                "    k     k    ",
                " NNNNNNNNNNNNN ",
            ], ["R": RGBA(r: 236, g: 52, b: 96), "W": RGBA(r: 255, g: 200, b: 214), "k": K, "N": RGBA(r: 236, g: 52, b: 96)], bare: ["k"]),
            .jester: PixelArt.outlined([
                "Y      Y      Y",
                " R     G     Y ",
                " RR   GGG   YY ",
                " RRR GGGGG YYY ",
                "  RRRGGGGGYYY  ",
                "  RRRRGGGYYYY  ",
                "  RRRRGGGYYYY  ",
                " WWWWWWWWWWWWW ",
                " wwwwwwwwwwwww ",
            ], ["Y": Y, "R": R, "G": G, "W": W, "w": w]),
            .bunny: PixelArt.outlined([
                " WW     WW ",
                "WWWW   WWWW",
                "WppW   WppW",
                "WppW   WppW",
                "WppW   WppW",
                "WppW   WppW",
                "WppW   WppW",
                " WpW   WpW ",
                " WWW   WWW ",
                "kkkkkkkkkkk",
            ], ["W": W, "p": pink, "k": RGBA(r: 255, g: 156, b: 190)]),
            .kingsday: PixelArt.outlined([
                "W     W     W",
                "O    OOO    O",
                "OO  OOOOO  OO",
                "OOOOOOOOOOOOO",
                "ORoOBoRoBoORO",
                "OOOOOOOOOOOOO",
            ], ["W": W, "O": O, "o": o, "R": R, "B": B]),
            .liberation: PixelArt.outlined([
                "   RRRRRRR ",
                "   RRRRRRRR",
                "   WWWWWWWW",
                "   WWWWWWWW",
                "   BBBBBBBB",
                "   BBBBBBB ",
                "   k       ",
                "   k       ",
                "OOOOOOOOOOO",
            ], ["R": RGBA(r: 200, g: 30, b: 50), "W": W, "B": RGBA(r: 30, g: 70, b: 150), "k": N, "O": O], bare: ["k"]),
            .flowers: PixelArt.outlined([
                " P   Y   R   B ",
                "PYP YWY RYR BYB",
                " P GGY G R GBG ",
                "GGGGGGGGGGGGGGG",
            ], ["P": RGBA(r: 246, g: 120, b: 190), "Y": Y, "W": W, "R": RGBA(r: 240, g: 80, b: 80), "B": RGBA(r: 120, g: 170, b: 250), "G": G]),
            .dove: PixelArt.outlined([
                "   WW      ",
                "  WWKW     ",
                " YWWWW     ",
                "   WWWWW  W",
                "   wWWWWWWW",
                "    wwWWWww",
                "     wwww  ",
            ], ["W": W, "w": w, "K": K, "Y": O]),
            .cap: PixelArt.outlined([
                "    BBBBB      ",
                "  BBBBWBBBB    ",
                " BBBBBBBBBBB   ",
                " BBBBBBBBBBB   ",
                " bbbbbbbbbbbbbb",
            ], ["B": B, "b": b, "W": W]),
            .witch: PixelArt.outlined([
                "         Pp ",
                "        PPp ",
                "       PPPp ",
                "      PPPPp ",
                "     PPPPPp ",
                "     PPPPPPp",
                "    PPPPPPPp",
                "    YYYYYYYY",
                "    PPPPPPPp",
                "PPPPPPPPPPPPPPPP",
                " pppppppppppppp ",
            ], ["P": P, "p": p, "Y": Y]),
            .lantern: PixelArt.outlined([
                "     k     ",
                "    kkk    ",
                "  OOOOOOO  ",
                " OYYYYYYYO ",
                "OYYYWWWYYYO",
                "OYYYYWYYYYO",
                " OYYYYYYYO ",
                "  OOOOOOO  ",
                "kkkkkkkkkkk",
            ], ["k": K, "O": O, "Y": Y, "W": RGBA(r: 255, g: 250, b: 220)]),
            .pilgrim: PixelArt.outlined([
                "   KKKKKKK   ",
                "   KKKKKKK   ",
                "   KKKKKKK   ",
                "   KKKKKKK   ",
                "   NNYYYNN   ",
                "   KKYKYKK   ",
                "   KKYYYKK   ",
                "KKKKKKKKKKKKK",
            ], ["K": K, "N": N, "Y": Y], ink: RGBA(r: 16, g: 14, b: 20)),
            .mitre: PixelArt.outlined([
                "      R      ",
                "     RRR     ",
                "    RRYRR    ",
                "   RRYYYRR   ",
                "  RRRRYRRRR  ",
                " RRRRRYRRRRR ",
                " RRRRRYRRRRR ",
                " YYYYYYYYYYY ",
                " RRRRRRRRRRR ",
                " YYYYYYYYYYY ",
            ], ["R": R, "Y": Y]),
            .santa: PixelArt.outlined([
                "           WW ",
                "      RRR WWWW",
                "     RRRRRrWW ",
                "    RRRRRRRr  ",
                "   RRRRRRRRr  ",
                "  RRRRRRRRRRr ",
                "  RRRRRRRRRRr ",
                " WWWWWWWWWWWWW",
                " wWWWWWWWWWWWw",
            ], ["R": R, "r": r, "W": W, "w": w]),
            .diwali: PixelArt.outlined([
                "     Y     ",
                "    YRY    ",
                "     Y     ",
                "  NNNNNNN  ",
                "   nNNNn   ",
                "OYOYOYOYOYO",
                "yOyOyOyOyOy",
            ], ["Y": Y, "R": RGBA(r: 255, g: 120, b: 40), "N": RGBA(r: 196, g: 100, b: 56), "n": n, "O": O, "y": y]),
            .eid: PixelArt.outlined([
                "    YYY      ",
                "   YYy    Y  ",
                "  YYy    YYY ",
                "  YY      Y  ",
                "  YYy        ",
                "   YYyy      ",
                "    YYYYY    ",
                " GGGGGGGGGGG ",
            ], ["Y": Y, "y": y, "G": RGBA(r: 20, g: 130, b: 90)]),
        ]
    }()
}

/// Which hat is in season on a given day. Fixed dates, nth-weekday rules, dates worked out
/// from Easter, and tables (2026–2036) for the moon-based holidays. When two overlap, the
/// shorter one wins (a single day beats a season), then the earlier one in `Hat.allCases`.
enum HatCalendar {
    /// The hat for `date` in `calendar`'s time zone (nil: none today).
    static func hat(on date: Date, calendar: Calendar = .current) -> Hat? {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        guard let y = c.year, let m = c.month, let d = c.day else { return nil }
        let today = day(y, m, d)
        let hits = (windows(y - 1) + windows(y)).filter { today >= $0.start && today < $0.start + $0.days }
        let order = Hat.allCases
        return hits.min { a, b in
            a.days != b.days ? a.days < b.days : order.firstIndex(of: a.hat)! < order.firstIndex(of: b.hat)!
        }?.hat
    }

    struct Window { let hat: Hat; let start: Int; let days: Int }

    /// Every hat window that starts in `y` (days counted from 1 Jan 1970).
    static func windows(_ y: Int) -> [Window] {
        let e = easter(y)
        let kings = day(y, 4, 27)
        var w = [
            Window(hat: .party, start: day(y, 12, 31), days: 3),
            Window(hat: .valentine, start: day(y, 2, 14), days: 1),
            Window(hat: .jester, start: e - 49, days: 3),                        // Sunday–Tuesday before Ash Wednesday
            Window(hat: .bunny, start: e - 2, days: 4),                          // Good Friday – Easter Monday
            Window(hat: .kingsday, start: weekday(kings) == 1 ? kings - 1 : kings, days: 1),   // a Sunday moves to Saturday
            Window(hat: .liberation, start: day(y, 5, 5), days: 1),
            Window(hat: .flowers, start: nth(2, weekday: 1, y, 5), days: 1),     // Mother's Day
            Window(hat: .dove, start: e + 49, days: 2),                          // Pinksteren
            Window(hat: .cap, start: nth(3, weekday: 1, y, 6), days: 1),         // Father's Day
            Window(hat: .witch, start: day(y, 10, 15), days: 17),
            Window(hat: .lantern, start: day(y, 11, 11), days: 1),               // Sint-Maarten
            Window(hat: .pilgrim, start: nth(4, weekday: 5, y, 11), days: 1),    // Thanksgiving
            Window(hat: .mitre, start: day(y, 12, 1), days: 5),                  // Sinterklaas
            Window(hat: .santa, start: day(y, 12, 6), days: 25),
        ]
        func table(_ hat: Hat, _ dates: [Int: [(Int, Int)]], days: Int) {
            for (m, d) in dates[y] ?? [] { w.append(Window(hat: hat, start: day(y, m, d), days: days)) }
        }
        table(.lunar, lunarNewYear, days: 1)
        table(.diwali, diwali, days: 1)
        table(.eid, eid, days: 3)          // moon sighting can move it a day either way
        return w
    }

    // Lunar New Year's Day.
    static let lunarNewYear: [Int: [(Int, Int)]] = [
        2026: [(2, 17)], 2027: [(2, 6)], 2028: [(1, 26)], 2029: [(2, 13)], 2030: [(2, 3)], 2031: [(1, 23)],
        2032: [(2, 11)], 2033: [(1, 31)], 2034: [(2, 19)], 2035: [(2, 8)], 2036: [(1, 28)],
    ]
    // Diwali (Lakshmi Puja).
    static let diwali: [Int: [(Int, Int)]] = [
        2026: [(11, 8)], 2027: [(10, 29)], 2028: [(10, 17)], 2029: [(11, 5)], 2030: [(10, 26)], 2031: [(11, 14)],
        2032: [(11, 2)], 2033: [(10, 22)], 2034: [(11, 10)], 2035: [(10, 30)], 2036: [(10, 19)],
    ]
    // Eid al-Fitr and Eid al-Adha (Umm al-Qura; 2033 has two Eid al-Fitrs).
    static let eid: [Int: [(Int, Int)]] = [
        2026: [(3, 20), (5, 27)], 2027: [(3, 9), (5, 16)], 2028: [(2, 26), (5, 5)], 2029: [(2, 14), (4, 24)],
        2030: [(2, 5), (4, 13)], 2031: [(1, 25), (4, 2)], 2032: [(1, 14), (3, 22)], 2033: [(1, 3), (3, 11), (12, 23)],
        2034: [(3, 1), (12, 12)], 2035: [(2, 18), (12, 1)], 2036: [(2, 7), (11, 19)],
    ]

    /// Easter Sunday (Gregorian; Meeus/Jones/Butcher), as a day number.
    static func easter(_ y: Int) -> Int {
        let a = y % 19, b = y / 100, c = y % 100, d = b / 4, e = b % 4
        let f = (b + 8) / 25, g = (b - f + 1) / 3, h = (19 * a + b - d - g + 15) % 30
        let i = c / 4, k = c % 4, l = (32 + 2 * e + 2 * i - h - k) % 7, m = (a + 11 * h + 22 * l) / 451
        let month = (h + l - 7 * m + 114) / 31, dayOfMonth = (h + l - 7 * m + 114) % 31 + 1
        return day(y, month, dayOfMonth)
    }

    /// Days since 1 Jan 1970 for a Gregorian date (no time zones involved).
    static func day(_ y: Int, _ m: Int, _ d: Int) -> Int {
        let a = (14 - m) / 12, yy = y + 4800 - a, mm = m + 12 * a - 3
        return d + (153 * mm + 2) / 5 + 365 * yy + yy / 4 - yy / 100 + yy / 400 - 32045 - 2_440_588
    }

    /// 1 = Sunday … 7 = Saturday.
    static func weekday(_ day: Int) -> Int { ((day + 4) % 7 + 7) % 7 + 1 }   // 1 Jan 1970 was a Thursday

    /// The nth `weekday` (1 = Sunday) of a month.
    static func nth(_ n: Int, weekday wd: Int, _ y: Int, _ m: Int) -> Int {
        let first = day(y, m, 1)
        return first + (wd - weekday(first) + 7) % 7 + 7 * (n - 1)
    }

    /// "YYYY-MM-DD" for a day number (self-test messages).
    static func label(_ day: Int) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = TimeZone(identifier: "UTC")
        return f.string(from: Date(timeIntervalSince1970: Double(day) * 86400))
    }
}

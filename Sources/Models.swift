import Foundation

struct Poem: Codable, Identifiable, Equatable {
    var id: String
    var quote: String
    var title: String
    var author: String
    var dynasty: String
    var fullText: String
    var sourceCollection: String? = nil
    var sourceURL: String? = nil
    var isFamiliar: Bool? = nil
    var editorPick: Bool? = nil

    var attribution: String { "〔\(dynasty)〕\(author) ·《\(title)》" }

    func validated() throws -> Poem {
        guard !id.isEmpty, !quote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              quote.count <= 100, !title.isEmpty, !author.isEmpty else {
            throw LibraryError.invalidPoem
        }
        return self
    }
}

enum ReadingScope: String, Codable, CaseIterable, Identifiable {
    case discovery, classics, all
    var id: String { rawValue }
    var name: String {
        switch self { case .discovery: return "别集拾遗"; case .classics: return "熟悉名篇"; case .all: return "全部诗词" }
    }
    var detail: String {
        switch self {
        case .discovery: return "避开入门名篇，多读名家别集。"
        case .classics: return "重温熟悉的名篇与课内作品。"
        case .all: return "在整座诗库中随意走走。"
        }
    }
    func contains(_ poem: Poem) -> Bool {
        switch self {
        case .discovery: return poem.isFamiliar != true
        case .classics: return poem.isFamiliar == true
        case .all: return true
        }
    }
}

enum LibraryError: LocalizedError {
    case invalidPoem, emptyLibrary, duplicateID
    var errorDescription: String? {
        switch self {
        case .invalidPoem: return "诗句、篇名和作者不能为空；诗句请控制在 100 字以内。"
        case .emptyLibrary: return "诗词库为空，请重新构建应用。"
        case .duplicateID: return "诗词库中存在重复编号。"
        }
    }
}

enum ArtworkTheme: String, Codable, CaseIterable, Identifiable {
    case vermilion, mist, sand, night
    var id: String { rawValue }
    var name: String {
        switch self {
        case .vermilion: return "朱砂"
        case .mist: return "远青"
        case .sand: return "麦秋"
        case .night: return "月白"
        }
    }
    var subtitle: String {
        switch self {
        case .vermilion: return "一抹朱砂，万重山色"
        case .mist: return "山色空蒙，水墨留白"
        case .sand: return "日暖风轻，草木含香"
        case .night: return "一轮明月，满纸清辉"
        }
    }
    var backgroundHex: String {
        switch self {
        case .vermilion: return "F4F0E9"
        case .mist: return "EDF2EF"
        case .sand: return "F4F0E2"
        case .night: return "192830"
        }
    }
    var foregroundHex: String { self == .night ? "E8E6D9" : "303532" }
    var mountainHex: String {
        switch self {
        case .vermilion: return "CE6259"
        case .mist: return "537D77"
        case .sand: return "A69259"
        case .night: return "506D77"
        }
    }
}

enum DesktopMode: String, Codable, CaseIterable, Identifiable {
    case artwork, overlay
    var id: String { rawValue }
    var name: String { self == .artwork ? "诗意画境" : "保留原壁纸" }
}

enum PoemPosition: String, Codable, CaseIterable, Identifiable {
    case upper, center, lower
    var id: String { rawValue }
    var name: String {
        switch self { case .upper: return "偏上"; case .center: return "居中"; case .lower: return "偏下" }
    }
    var verticalFraction: Double {
        switch self { case .upper: return 0.73; case .center: return 0.59; case .lower: return 0.39 }
    }
}

enum PoemFont: String, Codable, CaseIterable, Identifiable {
    case brush, song, modern
    var id: String { rawValue }
    var name: String {
        switch self { case .brush: return "书法"; case .song: return "宋体"; case .modern: return "简洁" }
    }
}

enum PoemWeight: String, Codable, CaseIterable, Identifiable {
    case light, medium, bold
    var id: String { rawValue }
    var name: String {
        switch self { case .light: return "清瘦"; case .medium: return "适中"; case .bold: return "厚重" }
    }
}

enum OverlayInk: String, Codable, CaseIterable, Identifiable {
    case light, dark
    var id: String { rawValue }
    var name: String { self == .light ? "浅色字" : "深色字" }
}

enum Rotation: String, Codable, CaseIterable, Identifiable {
    case halfHour, twoHours, sixHours, daily, manual
    var id: String { rawValue }
    var name: String {
        switch self {
        case .halfHour: return "每半小时"
        case .twoHours: return "每 2 小时"
        case .sixHours: return "每 6 小时"
        case .daily: return "每天一首"
        case .manual: return "只手动切换"
        }
    }
    func nextDate(after date: Date, calendar: Calendar = .autoupdatingCurrent) -> Date? {
        switch self {
        case .halfHour: return date.addingTimeInterval(30 * 60)
        case .twoHours: return date.addingTimeInterval(2 * 60 * 60)
        case .sixHours: return date.addingTimeInterval(6 * 60 * 60)
        case .daily: return calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: date))
        case .manual: return nil
        }
    }
    func isDue(lastChange: Date, now: Date, calendar: Calendar = .autoupdatingCurrent) -> Bool {
        guard let next = nextDate(after: lastChange, calendar: calendar) else { return false }
        return now >= next
    }
}

struct Preferences: Codable, Equatable {
    var theme: ArtworkTheme = .vermilion
    var mode: DesktopMode = .artwork
    var position: PoemPosition = .upper
    var font: PoemFont = .brush
    var fontScale: Double = 1.0
    var overlayInk: OverlayInk = .light
    var rotation: Rotation = .daily
    var paused: Bool = false
    var visible: Bool = true
    var showWatermark: Bool = true
    var allDisplays: Bool = true
    var favoritesOnly: Bool = false
    var favoriteIDs: Set<String> = []
    var currentID: String = "wangwei-zhongnan"
    var usedIDs: [String] = ["wangwei-zhongnan"]
    var lastChange: Date = Date()
    // Optional for compatibility with v1.0 preferences and custom poems.
    var readingScope: ReadingScope? = .discovery
    var scope: ReadingScope { readingScope ?? .discovery }
    var followsPoem: Bool? = true
    var adaptsAtmosphere: Bool { followsPoem ?? true }
    var fontWeight: PoemWeight? = .medium
    var weight: PoemWeight { fontWeight ?? .medium }

    mutating func sanitize(validIDs: Set<String>) {
        fontScale = fontScale.isFinite ? min(1.6, max(0.6, fontScale)) : 1
        favoriteIDs.formIntersection(validIDs)
        usedIDs = Array(NSOrderedSet(array: usedIDs.filter { validIDs.contains($0) })) as? [String] ?? []
        if !validIDs.contains(currentID) { currentID = validIDs.sorted().first ?? "" }
    }
}

enum PoemSelection {
    static func pool(from poems: [Poem], preferences: Preferences) -> [Poem] {
        let favorites = poems.filter { preferences.favoriteIDs.contains($0.id) }
        if preferences.favoritesOnly && !favorites.isEmpty { return favorites }
        return poems.filter { preferences.scope.contains($0) }
    }

    // Exhaust the pool before repeating, including across app restarts.
    static func next(from poems: [Poem], preferences: Preferences, randomIndex: (Int) -> Int = { Int.random(in: 0..<$0) }) -> (id: String, used: [String])? {
        let pool = pool(from: poems, preferences: preferences)
        guard !pool.isEmpty else { return nil }
        if pool.count == 1 { return (pool[0].id, [pool[0].id]) }
        let used = Set(preferences.usedIDs)
        var available = pool.filter { !used.contains($0.id) && $0.id != preferences.currentID }
        var history = preferences.usedIDs
        if available.isEmpty {
            available = pool.filter { $0.id != preferences.currentID }
            history = [preferences.currentID]
        }
        let chosen = available[randomIndex(available.count)].id
        history.append(chosen)
        return (chosen, history)
    }
}

enum Library {
    static func load(from url: URL) throws -> [Poem] {
        let poems = try JSONDecoder().decode([Poem].self, from: Data(contentsOf: url))
        guard !poems.isEmpty else { throw LibraryError.emptyLibrary }
        guard Set(poems.map(\.id)).count == poems.count else { throw LibraryError.duplicateID }
        return try poems.map { try $0.validated() }
    }
}

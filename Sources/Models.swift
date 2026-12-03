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

    /// Concise title for desktop display: drops redundant ci-tune subtitles that repeat the quote.
    var compactTitle: String {
        let parts = title.split(separator: "·", maxSplits: 1).map(String.init)
        guard parts.count == 2 else { return title }
        let tune = parts[0].trimmingCharacters(in: .whitespaces)
        let subtitle = parts[1].trimmingCharacters(in: .whitespaces)
        guard tune.count >= 2 else { return title }
        let strip: (String) -> String = { $0.filter { !"\n\r\t ，。？！、；：".contains($0) } }
        let cleanSub = strip(subtitle)
        let cleanQuote = strip(quote)
        if (!cleanSub.isEmpty && cleanQuote.contains(cleanSub)) || title.count > 12 {
            return tune
        }
        return title
    }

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
        switch self { case .upper: return 0.72; case .center: return 0.58; case .lower: return 0.39 }
    }
}

enum PoemLayout: String, Codable, CaseIterable, Identifiable {
    case horizontal, vertical
    var id: String { rawValue }
    var name: String { self == .horizontal ? "横排" : "竖排" }
}

enum PoemAlignment: String, Codable, CaseIterable, Identifiable {
    case left, center
    var id: String { rawValue }
    var name: String { self == .left ? "偏左避图标" : "居中" }
    var horizontalFraction: Double { self == .left ? 0.39 : 0.50 }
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
    // Optional for compatibility with v1.0-v1.4 preferences and custom poems.
    var readingScope: ReadingScope? = .discovery
    var scope: ReadingScope { readingScope ?? .discovery }
    var followsPoem: Bool? = true
    var adaptsAtmosphere: Bool { followsPoem ?? true }
    var fontWeight: PoemWeight? = .medium
    var weight: PoemWeight { fontWeight ?? .medium }
    var layoutDirection: PoemLayout? = .horizontal
    var layout: PoemLayout { layoutDirection ?? .horizontal }
    var horizontalAlignment: PoemAlignment? = .center
    var alignment: PoemAlignment { horizontalAlignment ?? .center }
    var minimalPunctuation: Bool? = false
    var usesMinimalPunctuation: Bool { minimalPunctuation ?? false }
    var followsSystemDarkMode: Bool? = false
    var adaptsSystemAppearance: Bool { followsSystemDarkMode ?? false }
    var showFooterBrand: Bool? = false
    var showsFooterBrand: Bool { showFooterBrand ?? false }
    var hiddenIDs: Set<String>? = nil
    var hidden: Set<String> { hiddenIDs ?? [] }

    mutating func sanitize(validIDs: Set<String>) {
        fontScale = fontScale.isFinite ? min(1.6, max(0.6, fontScale)) : 1
        favoriteIDs.formIntersection(validIDs)
        if var hid = hiddenIDs {
            hid.formIntersection(validIDs)
            hiddenIDs = hid.isEmpty ? nil : hid
        }
        usedIDs = Array(NSOrderedSet(array: usedIDs.filter { validIDs.contains($0) })) as? [String] ?? []
        if !validIDs.contains(currentID) { currentID = validIDs.sorted().first ?? "" }
    }
}

enum PoemSelection {
    static func pool(from poems: [Poem], preferences: Preferences) -> [Poem] {
        let favorites = poems.filter { preferences.favoriteIDs.contains($0.id) }
        if preferences.favoritesOnly && !favorites.isEmpty { return favorites }
        let scoped = poems.filter { preferences.scope.contains($0) }
        let hidden = preferences.hidden
        guard !hidden.isEmpty else { return scoped }
        let visible = scoped.filter { !hidden.contains($0.id) }
        return visible.isEmpty ? scoped : visible
    }

    // Exhaust the pool before repeating, including across app restarts,
    // while preferring a different author than the current poem when available.
    static func next(from poems: [Poem], preferences: Preferences, randomIndex: (Int) -> Int = { Int.random(in: 0..<$0) }) -> (id: String, used: [String])? {
        let pool = pool(from: poems, preferences: preferences)
        guard !pool.isEmpty else { return nil }
        if pool.count == 1 { return (pool[0].id, [pool[0].id]) }
        let currentAuthor = poems.first { $0.id == preferences.currentID }?.author
        let used = Set(preferences.usedIDs)
        var available = pool.filter { !used.contains($0.id) && $0.id != preferences.currentID }
        var history = preferences.usedIDs
        if available.isEmpty {
            available = pool.filter { $0.id != preferences.currentID }
            history = [preferences.currentID]
        }
        let candidates: [Poem]
        if let currentAuthor {
            let varied = available.filter { $0.author != currentAuthor }
            candidates = varied.isEmpty ? available : varied
        } else {
            candidates = available
        }
        let chosen = candidates[randomIndex(candidates.count)].id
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

enum PoemLineFormatter {
    private static let nonTextChars: Set<Character> = Set("\n\r\t 　\u{2009}，。？！、；：,.!?;:《》「」")
    private static let strongBreaks: Set<Character> = Set("。！？；")
    private static let trailingDroppable: Set<Character> = Set("，。；、")
    static let hangingPunctuation: Set<Character> = Set("。，！？；")

    static func hanziCount(_ text: String) -> Int {
        text.reduce(0) { $0 + (nonTextChars.contains($1) ? 0 : 1) }
    }

    static func formatLines(quote: String, layout: PoemLayout, minimalPunctuation: Bool) -> [String] {
        let rawLines = quote.split(separator: "\n", omittingEmptySubsequences: true).map {
            String($0).trimmingCharacters(in: .whitespaces)
        }
        var lines: [String]
        if rawLines.count > 1 {
            lines = rawLines
        } else {
            let single = rawLines.first ?? quote
            lines = layout == .vertical ? splitForVertical(single) : splitForHorizontal(single)
        }
        return lines.map { polishLine($0, layout: layout, minimalPunctuation: minimalPunctuation) }
            .filter { !$0.isEmpty }
    }

    private static func splitForHorizontal(_ quote: String) -> [String] {
        guard hanziCount(quote) > 14 else { return [quote] }
        guard let split = bestBalancedSplit(quote) else { return [quote] }
        var result = [split.0, split.1]
        // If either half is still quite long (e.g. > 16 Hanzi), allow one more clean split.
        var expanded: [String] = []
        for piece in result {
            if hanziCount(piece) > 16, let sub = bestBalancedSplit(piece) {
                expanded.append(sub.0)
                expanded.append(sub.1)
            } else {
                expanded.append(piece)
            }
        }
        result = expanded
        return result
    }

    private static func bestBalancedSplit(_ text: String) -> (String, String)? {
        let total = hanziCount(text)
        guard total >= 9 else { return nil }
        let minSide = max(4, total / 4)

        func pick(among marks: Set<Character>) -> (String, String)? {
            var bestPair: (String, String)?
            var bestScore = Int.max
            var seen = 0
            for idx in text.indices {
                let ch = text[idx]
                if !nonTextChars.contains(ch) { seen += 1 }
                guard marks.contains(ch) else { continue }
                let next = text.index(after: idx)
                guard next < text.endIndex else { continue }
                let right = total - seen
                guard seen >= minSide && right >= minSide else { continue }
                let imbalance = abs(seen - right)
                if imbalance < bestScore {
                    bestScore = imbalance
                    bestPair = (
                        String(text[...idx]).trimmingCharacters(in: .whitespaces),
                        String(text[next...]).trimmingCharacters(in: .whitespaces)
                    )
                }
            }
            return bestPair
        }

        // Prefer sentence-ending breaks (。！？；) before comma breaks (，); never split on ci-dunhao (、).
        return pick(among: strongBreaks) ?? pick(among: Set("，"))
    }

    private static func splitForVertical(_ quote: String) -> [String] {
        // Split at natural sentence/clause pauses, then merge very short stubs into graceful 5-11 char columns.
        var clauses: [String] = []
        var buffer = ""
        for ch in quote {
            buffer.append(ch)
            if ch == "。" || ch == "！" || ch == "？" || ch == "；" || ch == "，" {
                clauses.append(buffer)
                buffer = ""
            }
        }
        if !buffer.isEmpty { clauses.append(buffer) }
        guard clauses.count > 1 else { return [quote] }

        var columns: [String] = []
        for clause in clauses {
            if let last = columns.last {
                let lastLen = hanziCount(last)
                let currLen = hanziCount(clause)
                if (lastLen <= 4 || currLen <= 4) && (lastLen + currLen <= 11) {
                    columns[columns.count - 1] = last + clause
                    continue
                }
            }
            columns.append(clause)
        }
        if columns.count > 4, let split = bestBalancedSplit(quote) {
            return [split.0, split.1]
        }
        return columns
    }

    private static func polishLine(_ line: String, layout: PoemLayout, minimalPunctuation: Bool) -> String {
        // Soften ci-tune dunhao (、) which reads awkwardly in large calligraphy.
        var out = line.replacingOccurrences(of: "、", with: (layout == .vertical || minimalPunctuation) ? "" : "\u{2009}")
        if minimalPunctuation {
            while let last = out.last, trailingDroppable.contains(last) {
                out.removeLast()
            }
            if layout == .horizontal {
                out = out.replacingOccurrences(of: "。", with: "　")
                    .replacingOccurrences(of: "，", with: "　")
                    .replacingOccurrences(of: "；", with: "　")
            } else {
                out = out.replacingOccurrences(of: "。", with: " ")
                    .replacingOccurrences(of: "，", with: " ")
                    .replacingOccurrences(of: "；", with: " ")
            }
        }
        return out.trimmingCharacters(in: .whitespaces)
    }
}

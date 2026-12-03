import Foundation

final class MemoryDefaults: UserDefaults {
    var values: [String: Any] = [:]
    override func data(forKey key: String) -> Data? { values[key] as? Data }
    override func bool(forKey key: String) -> Bool { values[key] as? Bool ?? false }
    override func set(_ value: Any?, forKey key: String) { values[key] = value }
}

var assertions = 0
func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
    assertions += 1
    if !condition() { fputs("FAIL: \(message)\n", stderr); exit(1) }
}

let poems = try Library.load(from: URL(fileURLWithPath: CommandLine.arguments[1]))
expect(poems.count >= 4000, "Expanded offline corpus contains at least 4000 works")
expect(Set(poems.map(\.author)).count >= 150, "Corpus spans at least 150 authors")
expect(poems.filter { $0.isFamiliar != true }.count > 3500, "Discovery pool substantially expanded")
for poem in poems {
    let normalized: (String) -> String = { $0.filter { !"\n\r\t ，。？！、；：？.!?".contains($0) } }
    expect(normalized(poem.fullText).contains(normalized(poem.quote)), "Quote exists in full text: \(poem.id)")
}

var prefs = Preferences()
prefs.readingScope = .all
var seen: Set<String> = [prefs.currentID]
for _ in 1..<poems.count {
    let next = PoemSelection.next(from: poems, preferences: prefs, randomIndex: { _ in 0 })!
    expect(!seen.contains(next.id), "Does not repeat before exhausting the library")
    seen.insert(next.id)
    prefs.currentID = next.id
    prefs.usedIDs = next.used
}
expect(seen.count == poems.count, "Visits every poem")
let newCycle = PoemSelection.next(from: poems, preferences: prefs, randomIndex: { _ in 0 })!
expect(newCycle.id != prefs.currentID, "Does not immediately repeat at cycle boundary")

prefs.favoriteIDs = [poems[0].id, poems[1].id]
prefs.favoritesOnly = true
let favorite = PoemSelection.next(from: poems, preferences: prefs, randomIndex: { _ in 0 })!
expect(prefs.favoriteIDs.contains(favorite.id), "Favorites filter restricts selection")
prefs.favoriteIDs = [poems[0].id]
let single = PoemSelection.next(from: poems, preferences: prefs)!
expect(single.id == poems[0].id, "One favorite works without an empty random range")
prefs.favoriteIDs = []
expect(PoemSelection.next(from: poems, preferences: prefs) != nil, "Empty favorites gracefully uses entire library")
expect(PoemSelection.next(from: [], preferences: prefs) == nil, "Empty corpus handled")

prefs.favoritesOnly = false
prefs.readingScope = .discovery
let discoveryPool = PoemSelection.pool(from: poems, preferences: prefs)
expect(discoveryPool.allSatisfy { $0.isFamiliar != true }, "Discovery excludes introductory classics")
expect(!discoveryPool.contains { $0.id == "wangwei-zhongnan" }, "Old introductory quote does not rotate by default")
prefs.readingScope = .classics
let classicsPool = PoemSelection.pool(from: poems, preferences: prefs)
expect(!classicsPool.isEmpty && classicsPool.allSatisfy { $0.isFamiliar == true }, "Classics remain separately available")
prefs.favoriteIDs = [discoveryPool[0].id]
prefs.favoritesOnly = true
expect(PoemSelection.pool(from: poems, preferences: prefs).map(\.id) == [discoveryPool[0].id], "Explicit favorites take precedence over reading scope")

let legacyJSON = try Data(contentsOf: URL(fileURLWithPath: "Resources/introductory-poems.json"))
let legacyPoems = try JSONDecoder().decode([Poem].self, from: legacyJSON)
expect(legacyPoems.count == 48 && legacyPoems[0].sourceURL == nil, "Original custom-poem schema still decodes")
let encodedPrefs = try JSONEncoder().encode(prefs)
var oldPreferences = try JSONSerialization.jsonObject(with: encodedPrefs) as! [String: Any]
oldPreferences.removeValue(forKey: "readingScope")
oldPreferences.removeValue(forKey: "followsPoem")
oldPreferences.removeValue(forKey: "fontWeight")
let upgraded = try JSONDecoder().decode(Preferences.self, from: JSONSerialization.data(withJSONObject: oldPreferences))
expect(upgraded.scope == .discovery, "Old preferences migrate to discovery without losing other settings")
expect(upgraded.theme == prefs.theme && upgraded.favoriteIDs == prefs.favoriteIDs && upgraded.currentID == prefs.currentID, "Existing appearance and favorites survive schema migration")
expect(upgraded.adaptsAtmosphere, "Old preferences default to matching the poem")
expect(upgraded.weight == .medium, "Old preferences default to readable medium lettering")

for (id, expected) in [("wangwei-zhongnan", PoeticMood.mountain), ("corpus-f4d0de34094354d1a6", .rain),
                       ("wangwei-shanju", .moon), ("dumu-shanxing", .autumn),
                       ("liuzongyuan-jiangxue", .snow), ("dufu-jueju", .spring),
                       ("libai-baidi", .river), ("libai-songyou", .dusk)] {
    let poem = poems.first { $0.id == id }!
    expect(PoemAtmosphere.resolve(poem).mood == expected, "Matches actual poem imagery: \(poem.title)")
}
func atmosphere(_ quote: String, title: String = "测试", full: String = "") -> AtmosphereStyle {
    PoemAtmosphere.resolve(Poem(id: "test-atmosphere", quote: quote, title: title, author: "测试", dynasty: "", fullText: full))
}
expect(atmosphere("夜雨滴空阶，孤灯照客衣。").isNight, "Rain at night gets a dark palette")
expect(!atmosphere("数峰清苦，商略黄昏雨。").isNight, "Dusk rain does not automatically become midnight")
expect(atmosphere("应念岭海经年，孤光自照，肝肺皆冰雪。").mood != .snow, "Metaphorical ice and snow do not cause a snowstorm")
expect(atmosphere("人间一笑，也无风雨也无晴。").mood != .rain, "Negated rain is not illustrated literally")
expect(atmosphere("海上生明月，天涯共此时。", full: "春风秋雨寒江雪，桃花扁舟流水。").mood == .moon, "Excerpt leads over conflicting scenery elsewhere in a long text")
expect(atmosphere("行到水穷处，坐看云起时。") == atmosphere("行到水穷处，坐看云起时。"), "Same poem resolves consistently without flicker")

func luminance(_ hex: String) -> Double {
    let value = UInt32(hex, radix: 16)!
    func linear(_ component: UInt32) -> Double {
        let v = Double(component) / 255
        return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * linear((value >> 16) & 255) + 0.7152 * linear((value >> 8) & 255) + 0.0722 * linear(value & 255)
}
for mood in PoeticMood.allCases {
    for night in [false, true] {
        let style = PoemAtmosphere.style(for: mood, night: night)
        let ink = luminance(style.foregroundHex)
        for hex in [style.skyHex, style.backgroundHex] {
            let bg = luminance(hex)
            expect((max(ink, bg) + 0.05) / (min(ink, bg) + 0.05) >= 4.5, "\(mood.name)(night=\(night)) keeps readable text contrast")
        }
    }
}
expect(atmosphere("窗外芭蕉窗里灯。").mood == .rain, "Banana leaves by window match rain rather than spring")
expect(atmosphere("岁月忽已晚，故人何处寻？").mood != .moon, "Time expressions like 岁月 do not trigger moon night scene")

let dupTitlePoem = Poem(id: "t1", quote: "山蹊小路归来晚，暮雪缤纷。", title: "采桑子·山蹊小路归来晚", author: "叶梦得", dynasty: "宋", fullText: "山蹊小路归来晚，暮雪缤纷。")
expect(dupTitlePoem.compactTitle == "采桑子", "compactTitle strips ci subtitle duplicating quote")
let cleanLine = PoemLineFormatter.formatLines(quote: "我见青山多妩媚，料青山、见我应如是。", layout: .horizontal, minimalPunctuation: false)
expect(cleanLine.count == 2 && !cleanLine.joined().contains("、"), "Long ci quote wraps into two lines and softens ci-dunhao")
let minimal = PoemLineFormatter.formatLines(quote: "当时明月在，曾照彩云归。", layout: .horizontal, minimalPunctuation: true)
expect(minimal == ["当时明月在　曾照彩云归"], "Minimal punctuation replaces inner comma with wide space and omits trailing period")
let verticalCols = PoemLineFormatter.formatLines(quote: "明月松间照，清泉石上流。", layout: .vertical, minimalPunctuation: true)
expect(verticalCols == ["明月松间照", "清泉石上流"], "Vertical layout splits couplet into two balanced columns")

var calendar = Calendar(identifier: .gregorian)
calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
let formatter = ISO8601DateFormatter()
let beforeMidnight = formatter.date(from: "2026-11-19T23:59:50+08:00")!
let afterMidnight = formatter.date(from: "2026-11-20T00:00:00+08:00")!
expect(Rotation.daily.nextDate(after: beforeMidnight, calendar: calendar) == afterMidnight, "Daily rotation uses local midnight")
expect(!Rotation.daily.isDue(lastChange: beforeMidnight, now: beforeMidnight, calendar: calendar), "Daily rotation stays within the day")
expect(Rotation.daily.isDue(lastChange: beforeMidnight, now: afterMidnight, calendar: calendar), "Daily rotation becomes due at midnight")
expect(Rotation.twoHours.isDue(lastChange: beforeMidnight, now: beforeMidnight.addingTimeInterval(7200)), "Interval becomes due at correct boundary")
expect(!Rotation.twoHours.isDue(lastChange: beforeMidnight, now: beforeMidnight.addingTimeInterval(7199)), "Interval does not run early")
expect(!Rotation.manual.isDue(lastChange: beforeMidnight, now: beforeMidnight.addingTimeInterval(999999)), "Manual mode never auto-advances")
calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
let springStart = formatter.date(from: "2027-03-14T00:00:00-08:00")!
expect(Rotation.daily.nextDate(after: springStart, calendar: calendar)!.timeIntervalSince(springStart) == 23 * 3600, "Daily rotation handles daylight saving")

prefs.fontScale = .infinity
prefs.currentID = "missing"
prefs.usedIDs = [poems[0].id, poems[0].id, "missing"]
prefs.favoriteIDs = [poems[1].id, "missing"]
prefs.hiddenIDs = [poems[2].id, "missing"]
prefs.sanitize(validIDs: Set(poems.map(\.id)))
expect(prefs.fontScale == 1, "Invalid scale clamped")
expect(prefs.usedIDs == [poems[0].id], "Stale and duplicate history removed")
expect(prefs.favoriteIDs == [poems[1].id], "Stale favorites removed")
expect(prefs.hidden == [poems[2].id], "Stale hidden IDs removed")
expect(poems.contains { $0.id == prefs.currentID }, "Missing current poem repaired")
let encoded = try JSONEncoder().encode(prefs)
let decoded = try JSONDecoder().decode(Preferences.self, from: encoded)
expect(decoded == prefs, "Preferences and rotation history survive restart")

try MainActor.assumeIsolated {
    let defaults = MemoryDefaults()
    var previous = Preferences()
    previous.theme = .mist
    previous.font = .song
    previous.fontScale = 1.25
    previous.favoriteIDs = ["wangwei-zhongnan"]
    previous.readingScope = nil
    previous.fontWeight = nil
    defaults.set(try JSONEncoder().encode(previous), forKey: "preferences.v1")
    let store = PoemStore(poems: poems, defaults: defaults)
    expect(store.preferences.scope == .discovery, "Actual migration enables discovery")
    expect(store.preferences.theme == .mist && store.preferences.font == .song && store.preferences.fontScale == 1.25, "Actual migration preserves appearance")
    expect(store.preferences.favoriteIDs == previous.favoriteIDs, "Actual migration preserves existing favorites")
    expect(store.preferences.weight == .medium, "Weight migration enables medium while preserving the selected font and size")
    expect(store.preferences.adaptsAtmosphere && store.preferences.mode == .artwork, "Atmosphere matching is enabled in the migrated app")
    expect(store.current.author == "姜夔" && store.current.quote.contains("商略黄昏雨"), "Upgrade opens with a less familiar source-checked poem")
    let openingID = store.current.id
    store.next()
    expect(store.canGoBack && store.current.id != openingID, "Advancing pushes previous poem onto back stack")
    store.previous()
    expect(store.current.id == openingID, "Previous returns to the prior poem")
    let hiddenTarget = store.current
    store.toggleHidden(hiddenTarget)
    expect(store.isHidden(hiddenTarget) && store.current.id != hiddenTarget.id, "Hiding current poem advances to another work")
    expect(!PoemSelection.pool(from: store.poems, preferences: store.preferences).contains { $0.id == hiddenTarget.id }, "Hidden poem is excluded from rotation pool")
    store.toggleHidden(hiddenTarget)
    expect(!store.isHidden(hiddenTarget), "Hidden poem can be restored")
    try store.add(quote: "只在此山中，云深不知处。", title: "寻隐者不遇", author: "贾岛", dynasty: "唐", fullText: "松下问童子，言师采药去。\n只在此山中，云深不知处。")
    let customID = store.current.id
    let restarted = PoemStore(poems: poems, defaults: defaults)
    expect(restarted.current.id == customID && restarted.customPoems.count == 1, "Restart preserves user-added poem and current selection")
    expect(restarted.preferences.favoriteIDs == previous.favoriteIDs, "Restart preserves pre-upgrade favorites")
    let poemBeforeAppearanceChange = restarted.current.id
    restarted.preferences.followsPoem = false
    expect(restarted.current.id == poemBeforeAppearanceChange, "Manual color choice does not change the poem")
    let manualRestart = PoemStore(poems: poems, defaults: defaults)
    expect(!manualRestart.preferences.adaptsAtmosphere && manualRestart.preferences.theme == .mist, "Manual palette choice survives restart")
    manualRestart.preferences.fontWeight = .bold
    let weightRestart = PoemStore(poems: poems, defaults: defaults)
    expect(weightRestart.preferences.weight == .bold && weightRestart.preferences.font == .song, "Selected weight and typeface survive restart")
    restarted.setReadingScope(.classics)
    expect(restarted.current.isFamiliar == true, "Changing reading scope immediately switches an excluded selection")
    restarted.preferences.favoritesOnly = true
    restarted.next()
    expect(restarted.current.id == "wangwei-zhongnan", "Explicit favorites still rotate after upgrade")
}

print("PASS: \(assertions) checks · \(poems.count) offline poems · rotation, favorites, formatting, night palettes, back stack, hidden filter")

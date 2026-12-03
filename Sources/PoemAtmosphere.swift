import Foundation

enum PoeticMood: String, Codable, CaseIterable {
    case mountain, rain, moon, autumn, snow, spring, river, dusk

    var name: String {
        switch self {
        case .mountain: return "空山"
        case .rain: return "烟雨"
        case .moon: return "月色"
        case .autumn: return "秋声"
        case .snow: return "霁雪"
        case .spring: return "春和"
        case .river: return "江远"
        case .dusk: return "暮色"
        }
    }
    var detail: String {
        switch self {
        case .mountain: return "断崖、疏枝与留白"
        case .rain: return "窗檐、庭院与细雨"
        case .moon: return "江岸、明月与倒影"
        case .autumn: return "疏林、落叶与石径"
        case .snow: return "雪野、枯枝与孤舟"
        case .spring: return "垂柳、花枝与春草"
        case .river: return "江湾、洲渚与行舟"
        case .dusk: return "夕照、古亭与归鸟"
        }
    }
}

struct AtmosphereStyle: Equatable {
    let mood: PoeticMood
    let isNight: Bool
    let skyHex: String
    let backgroundHex: String
    let foregroundHex: String
    let mountainHex: String
    let waterHex: String
    let accentHex: String

    var caption: String { "\(mood.name) · \(mood.detail)" }
}

enum PoemAtmosphere {
    private struct Rule {
        let mood: PoeticMood
        let terms: [(String, Double)]
    }
    private static let rules: [Rule] = [
        Rule(mood: .snow, terms: [("寒江雪", 17), ("风雪", 11), ("飞雪", 11), ("白雪", 10), ("暮雪", 11), ("雪满", 8), ("雪", 6), ("冰封", 10), ("冬", 4)]),
        Rule(mood: .rain, terms: [("黄昏雨", 16), ("夜雨", 12), ("雨夜", 12), ("烟雨", 12), ("风雨", 9), ("细雨", 10), ("春雨", 9), ("雨来", 9), ("疏雨", 9), ("骤雨", 9), ("听雨", 12), ("雨", 5), ("霖", 5)]),
        Rule(mood: .moon, terms: [("明月", 12), ("海上生明月", 8), ("月色", 11), ("月照", 10), ("月明", 11), ("月夜", 11), ("月近", 10), ("冷月", 10), ("秋月", 9), ("皓月", 11), ("月", 5), ("星河", 10), ("银河", 5), ("星斗", 7)]),
        Rule(mood: .autumn, terms: [("秋声", 12), ("霜叶", 13), ("枫林", 11), ("枫", 7), ("秋风", 9), ("深秋", 10), ("秋", 6), ("梧叶", 9), ("黄叶", 8), ("木落", 8), ("菊", 4), ("芦花", 4)]),
        Rule(mood: .spring, terms: [("春水", 10), ("春风", 8), ("春色", 9), ("春", 5), ("桃花", 9), ("杏花", 9), ("海棠", 7), ("梨花", 7), ("芳菲", 6), ("新绿", 8), ("花开", 6), ("芭蕉", 3), ("樱桃", 4), ("柳", 2), ("花", 1)]),
        Rule(mood: .river, terms: [("扁舟", 11), ("轻舟", 11), ("江流", 10), ("江水", 9), ("春江", 8), ("潮", 7), ("海", 6), ("江", 4), ("舟", 5), ("帆", 5), ("渡", 5), ("湖", 4), ("水", 2), ("清泉", 3)]),
        Rule(mood: .dusk, terms: [("夕阳", 13), ("斜阳", 13), ("落日", 13), ("夕照", 13), ("晚霞", 13), ("黄昏", 9), ("日暮", 10), ("暮", 2)]),
        Rule(mood: .mountain, terms: [("空山", 10), ("青山", 9), ("远山", 9), ("山中", 8), ("山", 3), ("峰", 4), ("岭", 4), ("云", 3), ("松", 3), ("竹", 3), ("林", 2)])
    ]

    static func resolve(_ poem: Poem) -> AtmosphereStyle {
        // The displayed excerpt leads. The rest of a long poem cannot drown it out.
        let quote = cleaned(poem.quote)
        let title = cleaned(poem.title)
        let full = cleaned(poem.fullText)
        var winner: PoeticMood = .mountain
        var best: Double = 0
        for rule in rules {
            func score(_ text: String) -> Double {
                rule.terms.reduce(0) { $0 + (text.contains($1.0) ? $1.1 : 0) }
            }
            let value = score(quote) + score(title) * 0.55 + score(full) * 0.10
            if value > best { best = value; winner = rule.mood }
        }
        // A distant moon in the source should not turn a daylight excerpt into night.
        let darkText = quote + title
        let night = ["夜雨", "雨夜", "夜深", "深夜", "夜半", "夜来", "更漏", "残灯", "孤灯", "寒灯"].contains { darkText.contains($0) }
        return style(for: winner, night: night)
    }

    private static func cleaned(_ text: String) -> String {
        var result = text
        for metaphor in ["肝肺皆冰雪", "冰雪聪明", "心如冰雪", "鬓如霜", "两鬓霜", "雪鬓", "霜鬓", "霜发", "白发", "暮成雪", "青丝成雪", "也无风雨也无晴", "无风雨", "雨过天晴"] {
            result = result.replacingOccurrences(of: metaphor, with: "")
        }
        return result
    }

    static func style(for mood: PoeticMood, night: Bool = false) -> AtmosphereStyle {
        let colors: (String, String, String, String, String, String)
        switch mood {
        case .mountain: colors = ("F2F2EA", "E3E7DC", "3D4C43", "6F897C", "D2DFD7", "9A9E83")
        case .rain:
            colors = night ? ("152730", "223A43", "EEEBDF", "607E85", "29444C", "A7998B")
                           : ("EFF1ED", "DCE5E4", "344A4B", "5C787A", "CDDAD9", "8B8276")
        case .moon: colors = ("142936", "243E49", "F0EDDE", "5D7C83", "2C4853", "C5B693")
        case .autumn: colors = ("F5EDDE", "EADCC4", "574738", "B38B62", "D7C6AB", "B86D43")
        case .snow: colors = ("F3F5F2", "DFE7E6", "354B53", "879DA5", "CBD9DD", "8097A0")
        case .spring: colors = ("F4F4E9", "E2EAD9", "384C42", "789878", "CDDCD1", "BF8F8D")
        case .river: colors = ("EEF2EB", "DCE9E5", "324D4B", "62958F", "BDD6D2", "829575")
        case .dusk: colors = ("F4E9DD", "E9C9B3", "5F4843", "A57E74", "D8B6A4", "CC8A63")
        }
        return AtmosphereStyle(mood: mood, isNight: mood == .moon || (mood == .rain && night),
                               skyHex: colors.0, backgroundHex: colors.1, foregroundHex: colors.2,
                               mountainHex: colors.3, waterHex: colors.4, accentHex: colors.5)
    }

    static func seed(for poem: Poem) -> UInt64 {
        poem.id.utf8.reduce(UInt64(14695981039346656037)) { ($0 ^ UInt64($1)) &* 1099511628211 }
    }
}

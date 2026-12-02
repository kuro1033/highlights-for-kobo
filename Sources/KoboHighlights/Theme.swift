import SwiftUI

/// Bear 風格配色主題
enum AppTheme: String, CaseIterable, Identifiable {
    case snow      // 白雪:白底 + Bear 招牌紅
    case charcoal  // 石墨:深灰底 + 朱紅
    case panic     // 夜航:藍黑底 + 黃
    case olive     // 橄欖:深橄欖底 + 黃綠
    case honey     // 蜂蜜:淡黃底 + 琥珀
    case mist      // 薄霧:淡藍底 + 霧藍

    var id: String { rawValue }

    var name: String {
        switch self {
        case .snow: return "白雪"
        case .charcoal: return "石墨"
        case .panic: return "夜航"
        case .olive: return "橄欖"
        case .honey: return "蜂蜜"
        case .mist: return "薄霧"
        }
    }

    var accent: Color {
        switch self {
        case .snow: return Color(hex: 0xD43031)
        case .charcoal: return Color(hex: 0xDE4938)
        case .panic: return Color(hex: 0xFFD500)
        case .olive: return Color(hex: 0x97BF0D)
        case .honey: return Color(hex: 0xC08A00)
        case .mist: return Color(hex: 0x4A90D9)
        }
    }

    var background: Color {
        switch self {
        case .snow: return .white
        case .charcoal: return Color(hex: 0x1F2224)
        case .panic: return Color(hex: 0x171B24)
        case .olive: return Color(hex: 0x2B2C24)
        case .honey: return Color(hex: 0xFDF3D7)
        case .mist: return Color(hex: 0xE9F1F8)
        }
    }

    /// 劃線卡片底色(比背景略亮)
    var cardBackground: Color {
        switch self {
        case .snow: return Color(hex: 0xF4F4F4)
        case .charcoal: return Color(hex: 0x2A2E30)
        case .panic: return Color(hex: 0x252B38)
        case .olive: return Color(hex: 0x3A3B33)
        case .honey: return Color(hex: 0xF5E7BE)
        case .mist: return Color(hex: 0xD9E6F2)
        }
    }

    var isDark: Bool {
        switch self {
        case .snow, .honey, .mist: return false
        case .charcoal, .panic, .olive: return true
        }
    }

    /// 劃線四色,依主題調整深淺(淺色主題用深色調,深色主題用亮色調)
    var highlightPalette: (yellow: Color, red: Color, green: Color, blue: Color) {
        switch self {
        case .snow:     return (Color(hex: 0xE6A700), Color(hex: 0xD43031), Color(hex: 0x2F9E44), Color(hex: 0x1971C2))
        case .charcoal: return (Color(hex: 0xFFD43B), Color(hex: 0xFF6B5B), Color(hex: 0x69DB7C), Color(hex: 0x74C0FC))
        case .panic:    return (Color(hex: 0xFFD500), Color(hex: 0xFF6B6B), Color(hex: 0x8CE99A), Color(hex: 0x91A7FF))
        case .olive:    return (Color(hex: 0xFFE066), Color(hex: 0xFF8787), Color(hex: 0xA9E34B), Color(hex: 0x66D9E8))
        case .honey:    return (Color(hex: 0xC77C02), Color(hex: 0xD9480F), Color(hex: 0x2B8A3E), Color(hex: 0x1864AB))
        case .mist:     return (Color(hex: 0xF08C00), Color(hex: 0xE03131), Color(hex: 0x2F9E44), Color(hex: 0x1C7ED6))
        }
    }

    /// 劃線左邊框顏色(Kobo 0=黃 1=紅 2=綠 3=藍)
    func highlightColor(raw: String?) -> Color {
        switch raw?.lowercased() {
        case "0", "yellow": return highlightPalette.yellow
        case "1", "red": return highlightPalette.red
        case "2", "green": return highlightPalette.green
        case "3", "blue", "navy": return highlightPalette.blue
        default: return accent
        }
    }
}

extension Color {
    init(hex: UInt) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

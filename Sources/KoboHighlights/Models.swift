import Foundation

/// 一本書(有劃線的)
struct Book: Identifiable, Hashable {
    let id: String          // ContentID / VolumeID
    let title: String
    let author: String
    let highlightCount: Int
    let noteCount: Int          // 其中使用者寫了筆記的筆數
    let lastHighlightDate: Date?
}

/// 一條劃線或筆記
struct Highlight: Identifiable, Hashable {
    let id: String          // BookmarkID
    let bookID: String
    let text: String
    let annotation: String? // note 類型才有,使用者自己寫的註解
    let dateCreated: Date?
    let chapterProgress: Double
    let type: HighlightType
    let colorRaw: String?     // Kobo 劃線顏色的原始值(數字或顏色名,依韌體版本而異)
    let chapterTitle: String? // 所在章節標題(從目錄解析,查不到時是 nil)

    enum HighlightType: String {
        case highlight
        case note
    }
}

/// 每日回顧用:劃線 + 書籍資訊
struct ReviewItem: Identifiable, Hashable {
    let id: String
    let highlight: Highlight
    let bookTitle: String
    let bookAuthor: String
}

extension Date {
    static let koboFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS"
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        return f
    }()

    static func fromKobo(_ s: String?) -> Date? {
        guard let s else { return nil }
        return koboFormatter.date(from: s)
    }

    var displayString: String {
        let f = DateFormatter()
        f.dateFormat = "yyyy/MM/dd"
        return f.string(from: self)
    }
}

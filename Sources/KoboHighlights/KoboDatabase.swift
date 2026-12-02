import Foundation
import SQLite3

/// 唯讀開啟 KoboReader.sqlite。
/// 為了避免裝置上的 DB 被鎖定或 WAL 狀態問題,一律先複製到暫存資料夾再開啟。
final class KoboDatabase {
    private var db: OpaquePointer?
    private let tempCopyURL: URL
    /// 劃線顏色欄位名稱,各韆體版本有 "Colour" 或 "Color" 兩種,啟動時偵測
    private var colorColumn: String?

    /// 原始檔案路徑(顯示用)
    let sourceURL: URL

    init(url: URL) throws {
        self.sourceURL = url
        self.colorColumn = nil

        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("KoboHighlights", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        let dest = tempDir.appendingPathComponent(UUID().uuidString + ".sqlite")
        try FileManager.default.copyItem(at: url, to: dest)

        // Kobo 的資料庫是 WAL 模式:最近的劃線可能還在 -wal 側檔裡,
        // 一併複製才不會漏資料
        for suffix in ["-wal", "-shm"] {
            let side = URL(fileURLWithPath: url.path + suffix)
            if FileManager.default.fileExists(atPath: side.path) {
                try? FileManager.default.copyItem(
                    at: side,
                    to: URL(fileURLWithPath: dest.path + suffix)
                )
            }
        }
        self.tempCopyURL = dest

        // 注意:WAL 模式的資料庫無法以純唯讀旗標開啟(SQLite 需要建立 -shm 檔)。
        // 這裡開的是暫存資料夾裡的私有複本,用可寫模式開啟不會影響原始檔案。
        var handle: OpaquePointer?
        let rc = sqlite3_open_v2(dest.path, &handle, SQLITE_OPEN_READWRITE, nil)
        guard rc == SQLITE_OK, let handle else {
            sqlite3_close(handle)
            throw KoboError.cannotOpen(url.lastPathComponent)
        }
        self.db = handle

        // 簡單驗證這是 Kobo 資料庫
        guard tableExists("Bookmark"), tableExists("content") else {
            sqlite3_close(handle)
            self.db = nil
            throw KoboError.notKoboDatabase
        }
        self.colorColumn = Self.existingColorColumn(handle)
        loadChapterMap()
    }

    // MARK: - 章節對應

    /// spine 順序(每本書的內容檔清單,依閱讀順序)與章節起始檔的標題
    /// 對應關係:劃線 ContentID 去掉 #fragment 後 = ContentType 9 的 ContentID;
    /// 章節標題來自 ContentType 899(目錄),同一檔案有多個標題時取目錄順序最前面那個
    private var spine: [String: [String]] = [:]                 // bookID -> [檔案 ContentID, 依順序]
    private var chapterTitles: [String: [String: String]] = [:] // bookID -> 檔案 -> 章節標題

    /// 目錄(ContentType 899)的 ContentID 有兩種格式:
    ///   kepub/新韌體: spinefile.xhtml#fragment
    ///   epub/舊格式:  spinefile.xhtml-1 (Kobo 加的章節序號後綴)
    /// 都要歸回 spine 檔案名
    private func spineFile(bookID: String, contentID: String) -> String? {
        var f = contentID.split(separator: "#", maxSplits: 1).first.map(String.init) ?? contentID
        if spine[bookID]?.contains(f) == true { return f }
        if let r = f.range(of: #"-\d+$"#, options: .regularExpression) {
            f = String(f[..<r.lowerBound])
            if spine[bookID]?.contains(f) == true { return f }
        }
        return nil
    }

    private func loadChapterMap() {
        var stmt: OpaquePointer?
        defer { sqlite3_finalize(stmt) }
        // spine(ContentType 9):檔案清單
        let spineSQL = """
        SELECT BookID, ContentID FROM content
        WHERE ContentType = 9 AND BookID <> '' AND VolumeIndex IS NOT NULL
        ORDER BY BookID, VolumeIndex
        """
        guard sqlite3_prepare_v2(db, spineSQL, -1, &stmt, nil) == SQLITE_OK else { return }
        while sqlite3_step(stmt) == SQLITE_ROW {
            spine[column(stmt, 0) ?? "", default: []].append(column(stmt, 1) ?? "")
        }

        // 目錄(ContentType 899):每個檔案取第一個標題
        sqlite3_finalize(stmt)
        stmt = nil
        let tocSQL = """
        SELECT BookID, ContentID, Title
        FROM content
        WHERE ContentType = 899 AND BookID <> '' AND Title IS NOT NULL
        ORDER BY VolumeIndex
        """
        guard sqlite3_prepare_v2(db, tocSQL, -1, &stmt, nil) == SQLITE_OK else { return }
        while sqlite3_step(stmt) == SQLITE_ROW {
            let bookID = column(stmt, 0) ?? ""
            if let file = spineFile(bookID: bookID, contentID: column(stmt, 1) ?? ""),
               let title = column(stmt, 2), chapterTitles[bookID]?[file] == nil {
                chapterTitles[bookID, default: [:]][file] = title
            }
        }
    }

    /// 解析一條劃線所在章節;檔案本身沒有目錄條目時,沿 spine 往前找最近的章節起始檔
    private func chapterTitle(bookID: String, contentID: String?) -> String? {
        guard let contentID,
              let files = spine[bookID],
              let titles = chapterTitles[bookID] else { return nil }
        // 劃線 ContentID 理論上無 fragment,保險起見去掉
        let file = contentID.split(separator: "#", maxSplits: 1).first.map(String.init) ?? contentID
        guard let idx = files.firstIndex(of: file) else { return nil }
        // ponytail: 每條劃線線性回掃 O(章節數),幾百個章節內無感;有效能問題再建二分索引
        for i in stride(from: idx, through: 0, by: -1) {
            if let t = titles[files[i]] { return t }
        }
        return nil
    }

    /// 查 Bookmark 表裡顏色欄位實際叫什麼
    private static func existingColorColumn(_ db: OpaquePointer?) -> String? {
        var stmt: OpaquePointer?
        defer { sqlite3_finalize(stmt) }
        guard sqlite3_prepare_v2(db, "PRAGMA table_info(Bookmark)", -1, &stmt, nil) == SQLITE_OK else { return nil }
        while sqlite3_step(stmt) == SQLITE_ROW {
            let name = String(cString: sqlite3_column_text(stmt, 1))
            if name == "Colour" || name == "Color" { return name }
        }
        return nil
    }

    deinit {
        if let db { sqlite3_close(db) }
        try? FileManager.default.removeItem(at: tempCopyURL)
        for suffix in ["-wal", "-shm"] {
            try? FileManager.default.removeItem(
                at: URL(fileURLWithPath: tempCopyURL.path + suffix)
            )
        }
    }

    private func tableExists(_ name: String) -> Bool {
        var stmt: OpaquePointer?
        defer { sqlite3_finalize(stmt) }
        let sql = "SELECT 1 FROM sqlite_master WHERE type='table' AND name=?"
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return false }
        sqlite3_bind_text(stmt, 1, name, -1, SQLITE_TRANSIENT)
        return sqlite3_step(stmt) == SQLITE_ROW
    }

    // MARK: - 查詢

    /// 所有有劃線/筆記的書,依最新劃線時間排序
    func fetchBooks() -> [Book] {
        let sql = """
        SELECT c.ContentID, c.Title, c.Attribution,
               COUNT(b.BookmarkID) AS cnt,
               COUNT(CASE WHEN b.Type = 'note' THEN 1 END) AS noteCnt,
               MAX(b.DateCreated) AS lastDate
        FROM Bookmark b
        JOIN content c ON b.VolumeID = c.ContentID AND c.ContentType = 6
        WHERE b.Type IN ('highlight','note')
          AND (b.Hidden IS NULL OR b.Hidden = 'false')
          AND b.Text IS NOT NULL AND TRIM(b.Text) <> ''
        GROUP BY c.ContentID
        ORDER BY lastDate DESC
        """
        var stmt: OpaquePointer?
        defer { sqlite3_finalize(stmt) }
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }

        var books: [Book] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            books.append(Book(
                id: column(stmt, 0) ?? "",
                title: column(stmt, 1) ?? "(未知書名)",
                author: cleanAuthor(column(stmt, 2)),
                highlightCount: Int(sqlite3_column_int(stmt, 3)),
                noteCount: Int(sqlite3_column_int(stmt, 4)),
                lastHighlightDate: Date.fromKobo(column(stmt, 5))
            ))
        }
        return books
    }

    /// 某本書的所有劃線,依章節進度排序
    func fetchHighlights(bookID: String) -> [Highlight] {
        let sql = """
        SELECT BookmarkID, VolumeID, Text, Annotation, DateCreated, ChapterProgress, Type, \(colorColumn ?? "NULL"), ContentID
        FROM Bookmark
        WHERE VolumeID = ?
          AND Type IN ('highlight','note')
          AND (Hidden IS NULL OR Hidden = 'false')
          AND Text IS NOT NULL AND TRIM(Text) <> ''
        ORDER BY ChapterProgress ASC, DateCreated ASC
        """
        var stmt: OpaquePointer?
        defer { sqlite3_finalize(stmt) }
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
        sqlite3_bind_text(stmt, 1, bookID, -1, SQLITE_TRANSIENT)

        var results: [Highlight] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            let contentID = column(stmt, 8)
            results.append(rowToHighlight(stmt, contentID: contentID))
        }
        return results
    }

    /// 全部劃線(每日回顧與全域搜尋用)
    func fetchAllReviewItems() -> [ReviewItem] {
        let sql = """
        SELECT b.BookmarkID, b.VolumeID, b.Text, b.Annotation, b.DateCreated,
               b.ChapterProgress, b.Type, \(colorColumn.map { "b." + $0 } ?? "NULL"), c.Title, c.Attribution
        FROM Bookmark b
        JOIN content c ON b.VolumeID = c.ContentID AND c.ContentType = 6
        WHERE b.Type IN ('highlight','note')
          AND (b.Hidden IS NULL OR b.Hidden = 'false')
          AND b.Text IS NOT NULL AND TRIM(b.Text) <> ''
        """
        var stmt: OpaquePointer?
        defer { sqlite3_finalize(stmt) }
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }

        var results: [ReviewItem] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            let h = rowToHighlight(stmt, contentID: nil)
            results.append(ReviewItem(
                id: h.id,
                highlight: h,
                bookTitle: column(stmt, 8) ?? "(未知書名)",
                bookAuthor: cleanAuthor(column(stmt, 9))
            ))
        }
        return results
    }

    // MARK: - Helpers

    private func rowToHighlight(_ stmt: OpaquePointer?, contentID: String?) -> Highlight {
        let rawAnnotation = column(stmt, 3)?.trimmingCharacters(in: .whitespacesAndNewlines)
        return Highlight(
            id: column(stmt, 0) ?? UUID().uuidString,
            bookID: column(stmt, 1) ?? "",
            text: (column(stmt, 2) ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            annotation: (rawAnnotation?.isEmpty == false) ? rawAnnotation : nil,
            dateCreated: Date.fromKobo(column(stmt, 4)),
            chapterProgress: sqlite3_column_double(stmt, 5),
            type: Highlight.HighlightType(rawValue: column(stmt, 6) ?? "highlight") ?? .highlight,
            colorRaw: column(stmt, 7),
            chapterTitle: chapterTitle(bookID: column(stmt, 1) ?? "", contentID: contentID)
        )
    }

    private func column(_ stmt: OpaquePointer?, _ index: Int32) -> String? {
        guard let cString = sqlite3_column_text(stmt, index) else { return nil }
        return String(cString: cString)
    }

    /// 作者欄常夾雜譯者與 \u{00a0},稍微清理
    private func cleanAuthor(_ raw: String?) -> String {
        guard let raw else { return "" }
        return raw
            .replacingOccurrences(of: "\u{00a0}", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

enum KoboError: LocalizedError {
    case cannotOpen(String)
    case notKoboDatabase

    var errorDescription: String? {
        switch self {
        case .cannotOpen(let name): return "無法開啟「\(name)」"
        case .notKoboDatabase: return "這個檔案不是有效的 KoboReader.sqlite 資料庫"
        }
    }
}

private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

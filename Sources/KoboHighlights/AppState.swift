import Foundation
import AppKit
import Combine

@MainActor
final class AppState: ObservableObject {
    @Published var books: [Book] = []
    @Published var selectedBookID: String?
    @Published var highlights: [Highlight] = []
    @Published var allItems: [ReviewItem] = []     // 每日回顧 + 全域搜尋用
    @Published var searchText: String = ""
    @Published var sourceDescription: String?      // 目前開啟的來源
    @Published var errorMessage: String?
    @Published var detectedDeviceURL: URL?         // 偵測到的 Kobo 裝置上的 DB
    @Published var newHighlightIDs: Set<String> = [] // 自上次開啟以來新增的劃線
    @Published var starredIDs: Set<String> = Set(
        UserDefaults.standard.stringArray(forKey: "starredHighlightIDs") ?? [])
    /// 側邊欄「重要劃線」的虛擬選擇 ID(不是真的書)
    static let starredSelectionID = "__starred__"
    /// 外觀主題(寫入 UserDefaults 持久化)
    @Published var theme: AppTheme {
        didSet { UserDefaults.standard.set(theme.rawValue, forKey: "theme") }
    }

    private var database: KoboDatabase?
    private var mountObservers: [NSObjectProtocol] = []

    init() {
        let raw = UserDefaults.standard.string(forKey: "theme") ?? ""
        theme = AppTheme(rawValue: raw) ?? .snow
        startWatchingForKoboDevice()
        // 啟動時掃一次已掛載的磁碟
        if let url = Self.scanMountedVolumesForKobo() {
            detectedDeviceURL = url
        }
    }

    deinit {
        let center = NSWorkspace.shared.notificationCenter
        for o in mountObservers { center.removeObserver(o) }
    }

    // MARK: - 開啟資料庫

    func open(url: URL) {
        do {
            let db = try KoboDatabase(url: url)
            database = db
            books = db.fetchBooks()
            allItems = db.fetchAllReviewItems()
            selectedBookID = books.first?.id
            loadHighlightsForSelection()
            sourceDescription = url.path
            markNewHighlights(from: Set(allItems.map(\.highlight.id)))
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func openFromDetectedDevice() {
        guard let url = detectedDeviceURL else { return }
        open(url: url)
    }

    func loadHighlightsForSelection() {
        guard let db = database, let bookID = selectedBookID else {
            highlights = []
            return
        }
        highlights = db.fetchHighlights(bookID: bookID)
    }

    /// 匯出用:直接向已開啟的資料庫查詢任一本書的劃線
    func fetchHighlights(for bookID: String) -> [Highlight] {
        database?.fetchHighlights(bookID: bookID) ?? []
    }
    // MARK: - 星號標記

    func toggleStar(_ id: String) {
        if starredIDs.contains(id) { starredIDs.remove(id) } else { starredIDs.insert(id) }
        UserDefaults.standard.set(Array(starredIDs), forKey: "starredHighlightIDs")
    }

    // MARK: - 新劃線偵測

    /// 對比磁碟上記錄的上次已見清單,找出新劃線;然後把這次全部合併寫回
    private func markNewHighlights(from currentIDs: Set<String>) {
        let seen = Self.loadSeenIDs()
        newHighlightIDs = currentIDs.subtracting(seen)
        Self.saveSeenIDs(seen.union(currentIDs))
    }

    private static var seenFileURL: URL? {
        guard let dir = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("KoboHighlights", isDirectory: true) else { return nil }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("seen-bookmark-ids.txt")
    }

    private static func loadSeenIDs() -> Set<String> {
        guard let url = seenFileURL,
              let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return Set(text.split(separator: "\n").map(String.init))
    }

    private static func saveSeenIDs(_ ids: Set<String>) {
        guard let url = seenFileURL else { return }
        try? ids.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
    }

    // MARK: - 搜尋

    var isSearching: Bool {
        !searchText.trimmingCharacters(in: .whitespaces).isEmpty
    }

    /// 全域搜尋結果:空白分隔多關鍵字,每個關鍵字都要命中。
    /// 每個關鍵字可加前綴限定欄位:@ 書名、# 筆記、* 劃線;不加前綴比對全部欄位。
    var searchResults: [ReviewItem] {
        let terms = searchText.split(separator: " ").map(String.init)
        guard !terms.isEmpty else { return [] }

        func fields(for item: ReviewItem, prefix: Character?) -> [String] {
            switch prefix {
            case "@", "＠": return [item.bookTitle, item.bookAuthor]
            case "#", "＃": return [item.highlight.annotation ?? ""]
            case "*", "＊": return [item.highlight.text]
            default:        return [item.highlight.text,
                                     item.highlight.annotation ?? "",
                                     item.bookTitle,
                                     item.bookAuthor]
            }
        }

        let prefixes = Set("@＠#＃*＊")
        return allItems.filter { item in
            terms.allSatisfy { raw in
                var term = Substring(raw)
                let prefix = term.first
                if let p = prefix, prefixes.contains(p) { term = term.dropFirst() }
                return fields(for: item, prefix: prefix).contains {
                    $0.localizedCaseInsensitiveContains(term)
                }
            }
        }
    }

    // MARK: - 每日回顧

    /// 用日期當種子,同一天抽到的劃線固定不變
    func dailyReviewItems(count: Int = 5) -> [ReviewItem] {
        guard !allItems.isEmpty else { return [] }
        let day = Calendar.current.ordinality(of: .day, in: .era, for: Date()) ?? 0
        var rng = SeededGenerator(seed: UInt64(day))
        return allItems.shuffled(using: &rng).prefix(count).map { $0 }
    }

    // MARK: - Kobo 裝置偵測

    private func startWatchingForKoboDevice() {
        let center = NSWorkspace.shared.notificationCenter
        let mount = center.addObserver(
            forName: NSWorkspace.didMountNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.detectedDeviceURL = Self.scanMountedVolumesForKobo()
            }
        }
        let unmount = center.addObserver(
            forName: NSWorkspace.didUnmountNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.detectedDeviceURL = Self.scanMountedVolumesForKobo()
            }
        }
        mountObservers = [mount, unmount]
    }

    nonisolated static func scanMountedVolumesForKobo() -> URL? {
        let fm = FileManager.default
        guard let volumes = try? fm.contentsOfDirectory(
            at: URL(fileURLWithPath: "/Volumes"),
            includingPropertiesForKeys: nil
        ) else { return nil }

        for volume in volumes {
            let candidate = volume.appendingPathComponent(".kobo/KoboReader.sqlite")
            if fm.fileExists(atPath: candidate.path) {
                return candidate
            }
        }
        return nil
    }
}

/// 可指定種子的隨機數產生器(每日回顧用)
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E3779B97F4A7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

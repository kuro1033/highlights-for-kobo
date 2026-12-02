import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject var state: AppState
    @State private var showDailyReview = false

    var body: some View {
        Group {
            if state.sourceDescription == nil {
                WelcomeView()
            } else {
                mainSplitView
            }
        }
        .frame(minWidth: 900, minHeight: 560)
        .background(state.theme.background)
        .tint(state.theme.accent)
        .preferredColorScheme(state.theme.isDark ? .dark : .light)
        .toolbar { toolbarContent }
        .sheet(isPresented: $showDailyReview) {
            DailyReviewView(items: state.dailyReviewItems())
        }
        .alert("發生錯誤", isPresented: .constant(state.errorMessage != nil)) {
            Button("好") { state.errorMessage = nil }
        } message: {
            Text(state.errorMessage ?? "")
        }
    }

    // MARK: - 主畫面

    private var mainSplitView: some View {
        NavigationSplitView {
            BookListView()
                .navigationSplitViewColumnWidth(min: 240, ideal: 300, max: 400)
        } detail: {
            if state.isSearching {
                SearchResultsView()
            } else if state.selectedBookID == AppState.starredSelectionID {
                StarredListView()
            } else if let bookID = state.selectedBookID,
                      let book = state.books.first(where: { $0.id == bookID }) {
                HighlightListView(book: book)
            } else {
                ContentUnavailableView("選一本書",
                                       systemImage: "book",
                                       description: Text("從左側清單選擇書籍以檢視劃線"))
            }
        }
        .searchable(text: $state.searchText,
                    placement: .toolbar,
                    prompt: "搜尋劃線、筆記或書名")
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItemGroup {
            if state.sourceDescription != nil {
                Button {
                    showDailyReview = true
                } label: {
                    Label("每日回顧", systemImage: "sparkles")
                }
                .help("每天隨機回顧幾條劃線")

                Menu {
                    ForEach(AppTheme.allCases) { t in
                        Button {
                            state.theme = t
                        } label: {
                            HStack {
                                Image(systemName: "circle.fill")
                                    .foregroundStyle(t.accent)
                                Text(t.name)
                                if state.theme == t {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    Label("主題", systemImage: "paintpalette")
                }

                Menu {
                    if let bookID = state.selectedBookID,
                       let book = state.books.first(where: { $0.id == bookID }) {
                        Button("匯出目前這本書…") {
                            let md = MarkdownExporter.markdown(for: book, highlights: state.highlights)
                            MarkdownExporter.save(markdown: md, suggestedName: book.title)
                        }
                    }
                    Button("匯出全部書籍…") {
                        exportAll()
                    }
                } label: {
                    Label("匯出 Markdown", systemImage: "square.and.arrow.up")
                }
            }

            Button {
                openFilePicker()
            } label: {
                Label("開啟資料庫", systemImage: "folder")
            }
            .help("開啟 KoboReader.sqlite")
        }
    }

    private func exportAll() {
        let md = MarkdownExporter.markdown(books: state.books) { state.fetchHighlights(for: $0) }
        MarkdownExporter.save(markdown: md, suggestedName: "Kobo劃線匯出")
    }

    private func openFilePicker() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [UTType(filenameExtension: "sqlite") ?? .data]
        panel.title = "選擇 KoboReader.sqlite"
        panel.showsHiddenFiles = true   // .kobo 是隱藏資料夾
        if panel.runModal() == .OK, let url = panel.url {
            state.open(url: url)
        }
    }
}

// MARK: - 歡迎畫面

struct WelcomeView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "highlighter")
                .font(.system(size: 56))
                .foregroundStyle(.tint)
            Text("Kobo 劃線閱讀器")
                .font(.largeTitle.bold())
            Text("開啟 KoboReader.sqlite,瀏覽並匯出你的閱讀劃線")
                .foregroundStyle(.secondary)

            if state.detectedDeviceURL != nil {
                Button {
                    state.openFromDetectedDevice()
                } label: {
                    Label("偵測到 Kobo 裝置 — 立即讀取", systemImage: "bolt.fill")
                        .padding(.horizontal, 8)
                }
                .controlSize(.large)
                .buttonStyle(.borderedProminent)
            } else {
                Text("提示:接上 Kobo 閱讀器後會自動偵測\n或用右上角的資料夾按鈕手動選擇檔案")
                    .font(.callout)
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(40)
    }
}

// MARK: - 書籍列表

struct BookListView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        List(selection: $state.selectedBookID) {
            Section {
                HStack {
                    Label("重要劃線", systemImage: "star.fill")
                    Spacer()
                    Text("\(state.starredIDs.count)")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                .tag(AppState.starredSelectionID)
            }
            Section {
                ForEach(state.books) { book in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(book.title)
                            .font(.body)
                            .lineLimit(2)
                        HStack {
                            Text(book.author)
                                .lineLimit(1)
                            Spacer()
                            if book.noteCount > 0 {
                                HStack(spacing: 3) {
                                    Image(systemName: "note.text")
                                    Text("\(book.noteCount)")
                                        .monospacedDigit()
                                }
                                .font(.caption2)
                                .foregroundStyle(.orange)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1)
                                .background(.orange.opacity(0.12), in: Capsule())
                            }
                            Text("\(book.highlightCount)")
                                .monospacedDigit()
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1)
                                .background(.quaternary, in: Capsule())
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 3)
                    .tag(book.id)
                }
            } header: {
                Text("書籍(\(state.books.count))")
            }
        }
        .onChange(of: state.selectedBookID) { _, _ in
            state.loadHighlightsForSelection()
        }
    }
}

// MARK: - 劃線列表

struct HighlightListView: View {
    @EnvironmentObject var state: AppState
    let book: Book

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(book.title).font(.title2.bold())
                    Text(book.author).font(.subheadline).foregroundStyle(.secondary)
                    Text("\(state.highlights.count) 條劃線")
                        .font(.caption).foregroundStyle(.tertiary)
                }
                .padding(.bottom, 8)

                ForEach(groupedHighlights, id: \.chapter) { group in
                    if let chapter = group.chapter {
                        Text(chapter)
                            .font(.headline)
                            .foregroundStyle(.secondary)
                            .padding(.top, 8)
                    }
                    ForEach(group.items) { h in
                        HighlightCard(highlight: h,
                                      isNew: state.newHighlightIDs.contains(h.id))
                    }
                }
            }
            .padding(20)
            .frame(maxWidth: 720, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }

    /// 按章節分組
    private var groupedHighlights: [(chapter: String?, items: [Highlight])] {
        let hs = state.highlights
        var groups: [(chapter: String?, items: [Highlight])] = []
        for h in hs {
            if let last = groups.last, last.chapter == h.chapterTitle {
                groups[groups.count - 1].items.append(h)
            } else {
                groups.append((chapter: h.chapterTitle, items: [h]))
            }
        }
        return groups
    }
}

struct HighlightCard: View {
    @EnvironmentObject var state: AppState
    let highlight: Highlight
    var isNew = false
    @State private var flashCopied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if isNew {
                Text("新")
                    .font(.caption2.bold())
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(Color.accentColor.opacity(0.15), in: Capsule())
                    .foregroundStyle(.tint)
            }
            Text(highlight.text)
                .font(.body)
                .lineSpacing(4)
                .textSelection(.enabled)

            if let note = highlight.annotation {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "note.text")
                        .foregroundStyle(.orange)
                    Text(note)
                        .textSelection(.enabled)
                }
                .font(.callout)
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 6))
            }

            HStack {
                Text("進度 \(Int(highlight.chapterProgress * 100))%")
                if let date = highlight.dateCreated {
                    Text("·")
                    Text(date.displayString)
                }
                Spacer()
                Button {
                    state.toggleStar(highlight.id)
                } label: {
                    Image(systemName: state.starredIDs.contains(highlight.id) ? "star.fill" : "star")
                }
                .buttonStyle(.plain)
                .foregroundStyle(state.starredIDs.contains(highlight.id) ? .yellow : .secondary)
                .help("標記星號")
                Button {
                    copyToClipboard(highlight)
                } label: {
                    Image(systemName: flashCopied ? "checkmark" : "doc.on.doc")
                }
                .buttonStyle(.plain)
                .foregroundStyle(flashCopied ? Color.green : .secondary)
                .help("複製這條劃線")
            }
            .font(.caption)
            .foregroundStyle(.tertiary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(state.theme.cardBackground, in: RoundedRectangle(cornerRadius: 10))
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 2)
                .fill(borderColor)
                .frame(width: 3)
                .padding(.vertical, 10)
        }
    }

    /// 左邊框顏色:筆記用橘色,劃線用主題配色對應的 Kobo 顏色
    // ponytail: 數字對應(0=黃 1=紅 2=綠 3=藍)未對過真實裝置驗證,
    // 若接上 Kobo 發現顏色不對,以實際 DB 值修正 Theme.swift
    private var borderColor: Color {
        if highlight.type == .note { return .orange }
        return state.theme.highlightColor(raw: highlight.colorRaw)
    }

    private func copyToClipboard(_ h: Highlight) {
        var text = h.text
        if let note = h.annotation { text += "\n筆記:\(note)" }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        flashCopied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { flashCopied = false }
    }
}

// MARK: - 重要劃線(跨書籍)

struct StarredListView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        let items = state.allItems.filter { state.starredIDs.contains($0.id) }
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Label("重要劃線", systemImage: "star.fill")
                        .font(.title2.bold())
                    Text("\(items.count) 條")
                        .font(.caption).foregroundStyle(.tertiary)
                }
                .padding(.bottom, 8)

                ForEach(items) { item in
                    VStack(alignment: .leading, spacing: 6) {
                        HighlightCard(highlight: item.highlight,
                                      isNew: state.newHighlightIDs.contains(item.id))
                        Text("——《\(item.bookTitle)》")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .padding(.leading, 4)
                    }
                }

                if items.isEmpty {
                    ContentUnavailableView("還沒有星號標記",
                                           systemImage: "star",
                                           description: Text("在劃線卡片右下角點星號,就會集中到這裡"))
                }
            }
            .padding(20)
            .frame(maxWidth: 720, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }
}

// MARK: - 搜尋結果

struct SearchResultsView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        let results = state.searchResults
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                Text("搜尋結果:\(results.count) 條")
                    .font(.headline)
                    .padding(.bottom, 4)

                ForEach(results) { item in
                    VStack(alignment: .leading, spacing: 6) {
                        HighlightCard(highlight: item.highlight,
                                      isNew: state.newHighlightIDs.contains(item.highlight.id))
                        Text("——《\(item.bookTitle)》")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .padding(.leading, 4)
                    }
                }

                if results.isEmpty {
                    ContentUnavailableView.search(text: state.searchText)
                }
            }
            .padding(20)
            .frame(maxWidth: 720, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }
}

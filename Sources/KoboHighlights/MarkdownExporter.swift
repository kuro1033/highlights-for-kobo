import Foundation
import AppKit
import UniformTypeIdentifiers

enum MarkdownExporter {

    /// 匯出單本書
    static func markdown(for book: Book, highlights: [Highlight]) -> String {
        var lines: [String] = []
        lines.append("# \(book.title)")
        if !book.author.isEmpty {
            lines.append("")
            lines.append("作者:\(book.author)")
        }
        lines.append("")
        lines.append("共 \(highlights.count) 條劃線")
        lines.append("")
        lines.append("---")
        lines.append("")
        for h in highlights {
            lines.append(contentsOf: entryLines(for: h))
            lines.append("")
        }
        return lines.joined(separator: "\n")
    }

    /// 匯出全部書籍成單一檔案
    static func markdown(books: [Book], highlightsProvider: (String) -> [Highlight]) -> String {
        var parts: [String] = ["# Kobo 劃線匯出", ""]
        for book in books {
            let hs = highlightsProvider(book.id)
            guard !hs.isEmpty else { continue }
            parts.append("## \(book.title)")
            if !book.author.isEmpty { parts.append("作者:\(book.author)") }
            parts.append("")
            for h in hs {
                parts.append(contentsOf: entryLines(for: h))
                parts.append("")
            }
            parts.append("---")
            parts.append("")
        }
        return parts.joined(separator: "\n")
    }

    private static func entryLines(for h: Highlight) -> [String] {
        var lines: [String] = []
        // 多行劃線每行都要加引用符號
        for textLine in h.text.components(separatedBy: .newlines) {
            lines.append("> \(textLine)")
        }
        if let note = h.annotation {
            lines.append(">")
            lines.append("> **筆記:**\(note)")
        }
        if let date = h.dateCreated {
            lines.append("")
            lines.append("*\(date.displayString)*")
        }
        return lines
    }

    /// 跳出儲存面板並寫入檔案
    @MainActor
    static func save(markdown: String, suggestedName: String) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText]
        panel.nameFieldStringValue = sanitizeFilename(suggestedName) + ".md"
        panel.title = "匯出 Markdown"
        panel.prompt = "匯出"

        if panel.runModal() == .OK, let url = panel.url {
            try? markdown.write(to: url, atomically: true, encoding: .utf8)
        }
    }

    private static func sanitizeFilename(_ name: String) -> String {
        let invalid = CharacterSet(charactersIn: "/\\:?%*|\"<>")
        return name.components(separatedBy: invalid).joined(separator: "_")
    }
}

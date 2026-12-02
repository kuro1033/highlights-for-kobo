import SwiftUI

/// 每日回顧:每天用日期當種子固定抽出幾條劃線,像 Readwise 一樣複習
struct DailyReviewView: View {
    @Environment(\.dismiss) private var dismiss
    let items: [ReviewItem]
    @State private var index = 0

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Label("每日回顧", systemImage: "sparkles")
                    .font(.headline)
                Spacer()
                Text(Date().displayString)
                    .foregroundStyle(.secondary)
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding()

            Divider()

            if items.isEmpty {
                ContentUnavailableView("沒有劃線可回顧",
                                       systemImage: "book.closed",
                                       description: Text("先開啟一個 Kobo 資料庫"))
                    .frame(maxHeight: .infinity)
            } else {
                let item = items[index]
                VStack(spacing: 20) {
                    Spacer()

                    Text(item.highlight.text)
                        .font(.title3)
                        .lineSpacing(6)
                        .multilineTextAlignment(.leading)
                        .textSelection(.enabled)
                        .frame(maxWidth: 560)

                    if let note = item.highlight.annotation {
                        Label(note, systemImage: "note.text")
                            .font(.body)
                            .foregroundStyle(.orange)
                            .frame(maxWidth: 560, alignment: .leading)
                    }

                    VStack(spacing: 2) {
                        Text("《\(item.bookTitle)》")
                            .font(.callout.bold())
                        Text(item.bookAuthor)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    HStack(spacing: 16) {
                        Button {
                            index = max(0, index - 1)
                        } label: {
                            Image(systemName: "chevron.left")
                        }
                        .disabled(index == 0)

                        Text("\(index + 1) / \(items.count)")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)

                        Button {
                            index = min(items.count - 1, index + 1)
                        } label: {
                            Image(systemName: "chevron.right")
                        }
                        .disabled(index == items.count - 1)
                    }
                    .controlSize(.large)
                    .padding(.bottom, 24)
                }
                .padding(.horizontal, 32)
            }
        }
        .frame(width: 680, height: 480)
    }
}

# Highlights for Kobo（Kobo 劃線閱讀器）

macOS 原生圖形介面，用來瀏覽、搜尋、回顧並匯出你在 Kobo 電子書閱讀器上的劃線與筆記。

這是非官方、獨立開發的 App，與 Rakuten Kobo 沒有任何關係，也不是 Kobo 的產品或附屬工具。

Swift 套件名稱仍為 `KoboHighlights`。[English README](README.md)

## 資料安全

開啟資料庫時，App 會把 `KoboReader.sqlite`，以及若存在的 `-wal`、`-shm` 側檔，一併複製到暫存資料夾，之後只使用這份複本。裝置上的原始檔案不會被修改。

（Kobo 的資料庫採用 SQLite WAL 模式，暫存複本必須以可寫模式開啟，才能正常讀取。這個需求只套用在暫存資料夾裡的複本，不會影響裝置上的檔案。）

## 系統需求

- macOS 14 或更新版本
- [Xcode](https://developer.apple.com/xcode/)（或 Xcode Command Line Tools）

## 如何執行

**方法一（建議）：Xcode**

1. 雙擊 `Package.swift`，以 Xcode 開啟這個 Swift Package。
2. 等索引完成後，按 ⌘R 執行。

**方法二：終端機**

```bash
swift run
```

## 功能

- **自動偵測 Kobo 裝置** — 用 USB 接上 Kobo 閱讀器後，歡迎畫面會出現「立即讀取」按鈕；也可以隨時手動開啟任何 `KoboReader.sqlite`（工具列的資料夾按鈕已預設顯示隱藏檔，方便進入 `.kobo` 資料夾）。
- **雙欄瀏覽** — 左側書籍列表（含劃線數），右側劃線依章節分組顯示；你自己寫的筆記會另外標示出來。
- **劃線顏色** — 每張卡片會套用資料庫裡記錄的黃、紅、綠、藍色。
- **新劃線標記** — 相對上次開啟尚未看過的劃線，會標示為「新」。
- **星號** — 在劃線卡片上加上星號後，可在側邊欄的「重要劃線」清單集中查看。
- **搜尋** — 工具列搜尋框可同時比對劃線內容、筆記與書名。關鍵字可加前綴限定欄位：`@` 書名或作者、`#` 筆記、`*` 劃線本文；不加前綴則比對全部欄位。以空白分隔的多個關鍵字必須全部命中。
- **每日回顧** — 工具列的火花按鈕會以當天日期為種子抽出 5 條劃線，同一天內重開結果相同。
- **配色主題** — 內建六種主題：白雪、石墨、夜航、橄欖、蜂蜜、薄霧。
- **Markdown 匯出** — 可匯出目前這本書或全部書籍成單一 `.md` 檔，劃線以引用格式呈現，方便貼進 Obsidian 或 Notion。
- **單條複製** — 從劃線卡片複製該則內容。

純 SwiftUI，只使用系統內建的 SQLite3，沒有第三方依賴。

## 截圖

![依書籍與章節瀏覽劃線](docs/screenshots/book-highlights.png)

| 每日回顧 | 全文搜尋 |
|---|---|
| ![Daily review](docs/screenshots/daily-review.png) | ![Full-text search](docs/screenshots/search.png) |
| **重要劃線** | **歡迎畫面** |
| ![Starred highlights](docs/screenshots/starred.png) | ![Welcome screen](docs/screenshots/welcome.png) |

## 授權

本專案採用 [GNU General Public License v3.0](LICENSE)。Copyright (C) 2026 kuro1033.

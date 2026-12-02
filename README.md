# Highlights for Kobo

A native macOS GUI for Kobo highlights — browse, search, review, and export the passages and notes on your Kobo e-reader.

This is an unofficial, independently developed app and is not affiliated with, endorsed by, or associated with Rakuten Kobo.

The Swift package name remains `KoboHighlights`. [繁體中文說明](README.zh-TW.md)

## Data safety

When you open a database, the app copies `KoboReader.sqlite` and, if they exist, its sibling `-wal` and `-shm` files into a temporary folder, then uses only that copy. The original files on your Kobo device are never modified.

(Kobo databases use SQLite WAL mode, so the temporary copy is opened in a writable SQLite mode. That requirement applies only to the copy in the temp folder, not to the files on the device.)

## Requirements

- macOS 14 or later
- [Xcode](https://developer.apple.com/xcode/) (or the Xcode Command Line Tools)

## How to run

**Xcode (recommended)**

1. Double-click `Package.swift` to open this Swift package in Xcode.
2. Wait for indexing to finish, then press ⌘R.

**Terminal**

```bash
swift run
```

## Features

- **Auto-detect a Kobo device** — plug in a Kobo e-reader over USB and a “read now” button appears on the welcome screen. You can also open any `KoboReader.sqlite` file by hand (the toolbar folder button shows hidden files, so you can enter the `.kobo` folder).
- **Two-pane browsing** — books on the left (with highlight counts), highlights on the right, grouped by chapter. Your own notes are called out separately.
- **Highlight colors** — each card uses the yellow, red, green, or blue color recorded in the Kobo database.
- **New-highlight badges** — highlights you have not seen in a previous session are marked as new.
- **Stars** — star a highlight from its card and collect those passages in a dedicated sidebar list.
- **Search** — the toolbar search box matches highlight text, notes, and book titles. Prefix a term with `@` (title or author), `#` (notes), or `*` (highlight text) to limit the field; unprefixed terms still match everything. Multiple space-separated terms must all match.
- **Daily review** — the sparkles button draws five highlights using the date as a seed, so the same day always shows the same set (similar in spirit to a daily review queue).
- **Color themes** — six built-in themes: Snow, Charcoal, Night Flight, Olive, Honey, and Mist.
- **Markdown export** — export the current book or your entire library as a single `.md` file, with highlights as quotations, ready to paste into Obsidian or Notion.
- **Copy** — copy a single highlight from its card.

The app is written in SwiftUI and uses only the system SQLite3 library — no third-party dependencies.

## Screenshots

![Browse highlights by book and chapter](docs/screenshots/book-highlights.png)

| Daily Review | Search |
|---|---|
| ![Daily review](docs/screenshots/daily-review.png) | ![Full-text search](docs/screenshots/search.png) |
| **Starred highlights** | **Welcome screen** |
| ![Starred highlights](docs/screenshots/starred.png) | ![Welcome screen](docs/screenshots/welcome.png) |

## License

This project is licensed under the [GNU General Public License v3.0](LICENSE). Copyright (C) 2026 kuro1033.

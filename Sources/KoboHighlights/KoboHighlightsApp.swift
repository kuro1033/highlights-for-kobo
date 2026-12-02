import SwiftUI

@main
struct KoboHighlightsApp: App {
    @StateObject private var state = AppState()

    init() {
        // 讓 `swift run` 直接執行時也能正常顯示視窗並取得焦點
        NSApplication.shared.setActivationPolicy(.regular)
        DispatchQueue.main.async {
            NSApplication.shared.activate(ignoringOtherApps: true)
        }
    }

    var body: some Scene {
        WindowGroup("Kobo 劃線閱讀器") {
            ContentView()
                .environmentObject(state)
        }
        .windowStyle(.automatic)
        .commands {
            CommandGroup(replacing: .newItem) { }  // 不需要「新增」選單
        }
    }
}

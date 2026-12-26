import SwiftUI
import SwiftData

@main
@MainActor
struct AoiApp: App {
    private let container: ModelContainer?
    private let store: FocusStore?
    private let season: Season?

    init() {
        do {
            var temporary = false
            #if DEBUG
            temporary = ProcessInfo.processInfo.arguments.contains("-ui-testing")
            #endif
            if !temporary {
                try FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
            }
            let config = ModelConfiguration(isStoredInMemoryOnly: temporary)
            let database = try ModelContainer(for: FocusSession.self, configurations: config)
            let loadedStore = try FocusStore(database.mainContext)
            let loadedSeason = try Season.load()
            container = database
            store = loadedStore
            season = loadedSeason
        } catch {
            print("Aoi setup error: \(error)")
            container = nil
            store = nil
            season = nil
        }
    }

    var body: some Scene {
        WindowGroup {
            if let store, let season {
                HomeView(store: store, season: season)
                    .modifier(AmbienceModifier())
                    .environment(\.locale, Locale(identifier: "zh_TW"))
                    .preferredColorScheme(.dark)
            } else {
                ContentUnavailableView("暫時無法開啟畫室", systemImage: "externaldrive.badge.exclamationmark",
                                       description: Text("請確認裝置空間並重新開啟。現有紀錄不會被清除。"))
            }
        }
    }
}

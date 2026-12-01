import SwiftData
import SwiftUI

@main
struct HaoHaoJiZhangApp: App {
    @StateObject private var app = AppModel()
    @StateObject private var speaker = Speaker()
    private let container: ModelContainer

    init() {
        let options = LaunchOptions.current
        if options.resetSettings {
            SettingsKeys.resetAll()
        }
        if let level = options.fontLevel {
            UserDefaults.standard.set(level, forKey: SettingsKeys.fontLevel)
        }
        container = Self.makeContainer(inMemory: options.inMemory)
        if options.seedDemo {
            DemoData.seed(container.mainContext)
        }
    }

    private static func makeContainer(inMemory: Bool) -> ModelContainer {
        let schema = Schema([LedgerEntry.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
        if let container = try? ModelContainer(for: schema, configurations: [configuration]) {
            return container
        }
        // 万一手机里的数据打不开，也不要闪退
        let fallback = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try! ModelContainer(for: schema, configurations: [fallback])
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(app)
                .environmentObject(speaker)
                .modifier(AppAppearance())
        }
        .modelContainer(container)
    }
}

import Foundation

/// 启动参数：只在 UI 测试和自动截图时用到，正常打开 App 时全是默认值。
struct LaunchOptions {
    var inMemory = false
    var seedDemo = false
    var skipOnboarding = false
    var showOnboarding = false
    var disableSystemPrompts = false
    var resetSettings = false
    var scrollToBottom = false
    var screen: String? = nil
    var fontLevel: Int? = nil
    var voiceText: String? = nil

    static let current: LaunchOptions = parse(ProcessInfo.processInfo.arguments)

    static func parse(_ args: [String]) -> LaunchOptions {
        var options = LaunchOptions()
        #if DEBUG
        func value(after flag: String) -> String? {
            guard let i = args.firstIndex(of: flag), i + 1 < args.count else { return nil }
            return args[i + 1]
        }
        if args.contains("-uiTesting") {
            options.inMemory = true
            options.skipOnboarding = true
            options.disableSystemPrompts = true
            options.resetSettings = true
        }
        if args.contains("-demoData") { options.seedDemo = true }
        if args.contains("-showOnboarding") { options.showOnboarding = true }
        if args.contains("-scrollToBottom") { options.scrollToBottom = true }
        options.screen = value(after: "-screen")
        options.voiceText = value(after: "-voiceText")
        if let level = value(after: "-fontLevel") { options.fontLevel = Int(level) }
        #endif
        return options
    }
}

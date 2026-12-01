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
    var holdToast = false
    var screen: String? = nil
    var fontLevel: Int? = nil
    var voiceText: String? = nil
    /// 截图时把「今天」固定成某一天（格式 2026-11-26），每次截出来的账本、统计都一样
    var demoToday: Date? = nil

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
        if args.contains("-holdToast") { options.holdToast = true }
        options.screen = value(after: "-screen")
        options.voiceText = value(after: "-voiceText")
        if let level = value(after: "-fontLevel") { options.fontLevel = Int(level) }
        if let text = value(after: "-demoToday") { options.demoToday = Self.day(from: text) }
        #endif
        return options
    }

    /// "2026-11-26" → 那天上午 10 点（手机所在时区）
    static func day(from text: String) -> Date? {
        let parts = text.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        var c = DateComponents()
        c.year = parts[0]
        c.month = parts[1]
        c.day = parts[2]
        c.hour = 10
        return Calendar.app.date(from: c)
    }
}

/// 「现在」是什么时候。平时就是手机上的时间；
/// 自动截图时（启动参数 -demoToday）固定成某一天，截出来的账本、统计每次都一样。
enum AppClock {
    static func now() -> Date {
        #if DEBUG
        if let fixed = LaunchOptions.current.demoToday {
            return fixed
        }
        #endif
        return Date()
    }
}

import Foundation

/// 测试用的固定时间和日历（上海时区，周一是一周第一天）
enum TestClock {
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        c.locale = Locale(identifier: "zh_CN")
        c.firstWeekday = 2
        return c
    }

    static func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 10) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    /// 2026年11月26日 星期四 上午10点
    static let now = date(2026, 11, 26)
}

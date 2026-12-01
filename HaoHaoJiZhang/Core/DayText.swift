import Foundation

extension Calendar {
    /// App 统一用的日历：公历、中文、一周从星期一算起、手机当前时区。
    static var app: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.locale = Locale(identifier: "zh_CN")
        c.firstWeekday = 2
        c.timeZone = TimeZone.current
        return c
    }
}

enum DayMath {
    /// 记账的日期统一存成那天中午 12 点，换时区也不会跑到别的日子。
    static func noon(of date: Date, calendar: Calendar) -> Date {
        let start = calendar.startOfDay(for: date)
        return calendar.date(byAdding: .hour, value: 12, to: start) ?? start
    }

    /// 从 a 到 b 隔了几天（按日历日算）
    static func days(from a: Date, to b: Date, calendar: Calendar) -> Int {
        let s = calendar.startOfDay(for: a)
        let e = calendar.startOfDay(for: b)
        return calendar.dateComponents([.day], from: s, to: e).day ?? 0
    }

    /// 今天往前/往后 offset 天的中午
    static func day(offset: Int, from now: Date, calendar: Calendar) -> Date {
        let today = noon(of: now, calendar: calendar)
        return calendar.date(byAdding: .day, value: offset, to: today) ?? today
    }
}

enum DayText {
    static let weekdayNames = ["星期日", "星期一", "星期二", "星期三", "星期四", "星期五", "星期六"]

    static func weekday(_ date: Date, calendar: Calendar) -> String {
        let w = calendar.component(.weekday, from: date)
        return weekdayNames[(w - 1 + 7) % 7]
    }

    /// 「11月27日」，不是今年的加上「2025年」
    static func monthDay(_ date: Date, now: Date, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        let md = "\(c.month ?? 1)月\(c.day ?? 1)日"
        if c.year == calendar.component(.year, from: now) { return md }
        return "\(c.year ?? 0)年" + md
    }

    /// 「11月27日 星期四」
    static func full(_ date: Date, now: Date, calendar: Calendar) -> String {
        "\(monthDay(date, now: now, calendar: calendar)) \(weekday(date, calendar: calendar))"
    }

    /// 账本里的日期：「今天」「昨天」「11月27日 星期四」
    static func relative(_ date: Date, now: Date, calendar: Calendar) -> String {
        switch DayMath.days(from: date, to: now, calendar: calendar) {
        case 0: return "今天"
        case 1: return "昨天"
        default: return full(date, now: now, calendar: calendar)
        }
    }

    /// 记账页的日期选择说明：「今天」「昨天」「前天」，其他日子写全
    static func choice(_ date: Date, now: Date, calendar: Calendar) -> String {
        switch DayMath.days(from: date, to: now, calendar: calendar) {
        case 0: return "今天"
        case 1: return "昨天"
        case 2: return "前天"
        default: return full(date, now: now, calendar: calendar)
        }
    }

    /// 提醒时间：「晚上 8 点」「晚上 8 点半」「早上 7 点 15 分」
    static func clock(hour: Int, minute: Int) -> String {
        let period: String
        switch hour {
        case 0..<5: period = "凌晨"
        case 5..<9: period = "早上"
        case 9..<12: period = "上午"
        case 12..<13: period = "中午"
        case 13..<18: period = "下午"
        default: period = "晚上"
        }
        let h = hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour)
        let m: String
        switch minute {
        case 0: m = ""
        case 30: m = "半"
        default: m = " \(minute) 分"
        }
        return "\(period) \(h) 点\(m)"
    }
}

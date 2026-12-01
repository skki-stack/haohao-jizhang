import Foundation
import SwiftData

/// 演示数据：只在自动截图（启动参数 -demoData）时使用
enum DemoData {
    static func seed(_ context: ModelContext, now: Date = AppClock.now(), calendar: Calendar = .app) {
        let today = DayMath.noon(of: now, calendar: calendar)
        let dayOfMonth = calendar.component(.day, from: today)

        // 这个月：往前推 n 天，但不跑出这个月
        func thisMonth(_ daysAgo: Int) -> Date {
            let back = min(daysAgo, dayOfMonth - 1)
            return calendar.date(byAdding: .day, value: -back, to: today) ?? today
        }
        // 上个月的第 day 天
        func lastMonth(_ day: Int) -> Date {
            let startOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: today)) ?? today
            let start = calendar.date(byAdding: .month, value: -1, to: startOfMonth) ?? today
            let date = calendar.date(byAdding: .day, value: day - 1, to: start) ?? start
            return DayMath.noon(of: date, calendar: calendar)
        }

        let items: [(RecordCategory, Int, Date, String)] = [
            (.groceries, 3_550, thisMonth(0), "早市买的青菜和鸡蛋"),
            (.meals, 2_800, thisMonth(0), ""),
            (.medical, 28_000, thisMonth(1), "降压药"),
            (.pension, 420_000, thisMonth(2), ""),
            (.utilities, 15_600, thisMonth(3), "电费"),
            (.gifts, 100_000, thisMonth(4), "孙子考试考得好"),
            (.groceries, 6_820, thisMonth(5), ""),
            (.transport, 1_200, thisMonth(6), ""),
            (.phone, 5_000, thisMonth(8), ""),
            (.daily, 4_580, thisMonth(10), "洗衣粉、纸巾"),
            (.fromChildren, 100_000, thisMonth(12), "女儿给的"),
            (.groceries, 12_350, thisMonth(14), ""),
            (.groceries, 68_000, lastMonth(5), ""),
            (.medical, 52_000, lastMonth(12), ""),
            (.utilities, 21_000, lastMonth(15), ""),
            (.gifts, 50_000, lastMonth(20), ""),
            (.pension, 420_000, lastMonth(10), ""),
        ]
        for (index, item) in items.enumerated() {
            let entry = LedgerEntry(
                kind: item.0.kind,
                category: item.0,
                amountCents: item.1,
                date: item.2,
                note: item.3,
                createdAt: now.addingTimeInterval(-Double(index) * 60)
            )
            context.insert(entry)
        }
        try? context.save()
    }
}

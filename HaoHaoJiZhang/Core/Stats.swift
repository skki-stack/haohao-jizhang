import Foundation

/// 统计用的一笔记录（和数据库无关的纯数据，方便测试）
struct RecordSnapshot: Equatable {
    var kind: RecordKind
    var category: RecordCategory
    var amountCents: Int
    var date: Date
}

/// 某年某月
struct MonthKey: Hashable, Comparable {
    var year: Int
    var month: Int

    init(year: Int, month: Int) {
        self.year = year
        self.month = month
    }

    init(_ date: Date, calendar: Calendar) {
        let c = calendar.dateComponents([.year, .month], from: date)
        year = c.year ?? 2000
        month = c.month ?? 1
    }

    var previous: MonthKey { month == 1 ? MonthKey(year: year - 1, month: 12) : MonthKey(year: year, month: month - 1) }
    var next: MonthKey { month == 12 ? MonthKey(year: year + 1, month: 1) : MonthKey(year: year, month: month + 1) }

    func contains(_ date: Date, calendar: Calendar) -> Bool {
        MonthKey(date, calendar: calendar) == self
    }

    /// 「2026年11月」
    var title: String { "\(year)年\(month)月" }
    /// 「11月」
    var monthName: String { "\(month)月" }

    static func < (a: MonthKey, b: MonthKey) -> Bool {
        (a.year, a.month) < (b.year, b.month)
    }
}

/// 和上个月比
enum MonthComparison: Equatable {
    case more(Int)     // 多花了
    case less(Int)     // 少花了
    case same
    case noPrevious    // 上个月没记账，没法比
}

extension MonthComparison {
    /// 「比上个月多花了 150 元」——用文字说多还是少，从不写负数
    var sentence: String {
        switch self {
        case .more(let d): return "比上个月多花了 \(Money.yuan(d))"
        case .less(let d): return "比上个月少花了 \(Money.yuan(d))"
        case .same: return "和上个月花得一样多"
        case .noPrevious: return "上个月没有记账，没法比较"
        }
    }
}

/// 预算情况
enum BudgetStatus: Equatable {
    case notSet
    case within(remaining: Int)
    case exceeded(by: Int)
}

struct CategoryTotal: Equatable, Identifiable {
    var category: RecordCategory
    var cents: Int
    var count: Int
    var id: RecordCategory { category }
}

struct MonthSummary: Equatable {
    var month: MonthKey
    var expense: Int
    var income: Int
    var previousExpense: Int
    var comparison: MonthComparison
    var expenseBreakdown: [CategoryTotal]
    var recordCount: Int

    /// 花得最多的类别
    var topExpense: CategoryTotal? { expenseBreakdown.first }
}

struct DayGroup<Item> {
    var day: Date
    var items: [Item]
}

enum Stats {
    static func total(_ records: [RecordSnapshot], kind: RecordKind, month: MonthKey, calendar: Calendar) -> Int {
        records.reduce(0) { sum, r in
            (r.kind == kind && month.contains(r.date, calendar: calendar)) ? sum + r.amountCents : sum
        }
    }

    static func total(_ records: [RecordSnapshot], kind: RecordKind, sameDayAs day: Date, calendar: Calendar) -> Int {
        records.reduce(0) { sum, r in
            (r.kind == kind && calendar.isDate(r.date, inSameDayAs: day)) ? sum + r.amountCents : sum
        }
    }

    static func comparison(current: Int, previous: Int, previousHasRecords: Bool) -> MonthComparison {
        guard previousHasRecords else { return .noPrevious }
        if current > previous { return .more(current - previous) }
        if current < previous { return .less(previous - current) }
        return .same
    }

    /// 各类别合计，从多到少；同样多的按类别顺序
    static func breakdown(_ records: [RecordSnapshot], kind: RecordKind, month: MonthKey, calendar: Calendar) -> [CategoryTotal] {
        var sums: [RecordCategory: (Int, Int)] = [:]
        for r in records where r.kind == kind && month.contains(r.date, calendar: calendar) {
            let old = sums[r.category] ?? (0, 0)
            sums[r.category] = (old.0 + r.amountCents, old.1 + 1)
        }
        return sums
            .map { CategoryTotal(category: $0.key, cents: $0.value.0, count: $0.value.1) }
            .filter { $0.cents > 0 }
            .sorted { a, b in
                a.cents != b.cents ? a.cents > b.cents : a.category.order < b.category.order
            }
    }

    static func budget(spent: Int, budget: Int) -> BudgetStatus {
        guard budget > 0 else { return .notSet }
        if spent > budget { return .exceeded(by: spent - budget) }
        return .within(remaining: budget - spent)
    }

    static func summary(_ records: [RecordSnapshot], month: MonthKey, calendar: Calendar) -> MonthSummary {
        let expense = total(records, kind: .expense, month: month, calendar: calendar)
        let income = total(records, kind: .income, month: month, calendar: calendar)
        let previous = month.previous
        let previousExpense = total(records, kind: .expense, month: previous, calendar: calendar)
        let previousHasRecords = records.contains { previous.contains($0.date, calendar: calendar) }
        let count = records.filter { month.contains($0.date, calendar: calendar) }.count
        return MonthSummary(
            month: month,
            expense: expense,
            income: income,
            previousExpense: previousExpense,
            comparison: comparison(current: expense, previous: previousExpense, previousHasRecords: previousHasRecords),
            expenseBreakdown: breakdown(records, kind: .expense, month: month, calendar: calendar),
            recordCount: count
        )
    }

    /// 按天分组，新的日子在前；同一天里保持传进来的顺序
    static func groupByDay<Item>(_ items: [Item], calendar: Calendar, date: (Item) -> Date) -> [DayGroup<Item>] {
        var order: [Date] = []
        var buckets: [Date: [Item]] = [:]
        for item in items {
            let day = calendar.startOfDay(for: date(item))
            if buckets[day] == nil {
                order.append(day)
                buckets[day] = []
            }
            buckets[day]?.append(item)
        }
        return order.sorted(by: >).map { DayGroup(day: $0, items: buckets[$0] ?? []) }
    }
}

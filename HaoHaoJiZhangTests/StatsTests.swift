import XCTest
#if canImport(HaoHaoJiZhangCore)
@testable import HaoHaoJiZhangCore
#else
@testable import HaoHaoJiZhang
#endif

final class StatsTests: XCTestCase {
    private let cal = TestClock.calendar
    private let november = MonthKey(year: 2026, month: 11)

    private func r(_ category: RecordCategory, _ yuan: Int, _ month: Int, _ day: Int, year: Int = 2026) -> RecordSnapshot {
        RecordSnapshot(kind: category.kind, category: category, amountCents: yuan * 100, date: TestClock.date(year, month, day, hour: 12))
    }

    /// 11 月：买菜 1200、人情红包 500、水电燃气 370、看病买药 280，一共 2350；退休金 4200
    /// 10 月：一共花了 2200
    private var sample: [RecordSnapshot] {
        [
            r(.groceries, 500, 11, 2), r(.groceries, 700, 11, 20),
            r(.gifts, 500, 11, 8),
            r(.utilities, 370, 11, 10),
            r(.medical, 280, 11, 25),
            r(.pension, 4200, 11, 15),
            r(.groceries, 1500, 10, 5), r(.medical, 700, 10, 18),
            r(.pension, 4200, 10, 15),
        ]
    }

    func testMonthTotals() {
        XCTAssertEqual(Stats.total(sample, kind: .expense, month: november, calendar: cal), 235_000)
        XCTAssertEqual(Stats.total(sample, kind: .income, month: november, calendar: cal), 420_000)
        XCTAssertEqual(Stats.total(sample, kind: .expense, month: november.previous, calendar: cal), 220_000)
    }

    func testMonthBoundaries() {
        // 11 月 30 日晚上 11 点和 12 月 1 日凌晨不能算到一个月里
        let late = RecordSnapshot(kind: .expense, category: .meals, amountCents: 100, date: TestClock.date(2026, 11, 30, hour: 23))
        let early = RecordSnapshot(kind: .expense, category: .meals, amountCents: 200, date: TestClock.date(2026, 12, 1, hour: 0))
        XCTAssertEqual(Stats.total([late, early], kind: .expense, month: november, calendar: cal), 100)
        XCTAssertEqual(Stats.total([late, early], kind: .expense, month: november.next, calendar: cal), 200)
    }

    func testDayTotal() {
        let records = [r(.groceries, 35, 11, 26), r(.meals, 20, 11, 26), r(.pension, 4200, 11, 26), r(.groceries, 99, 11, 25)]
        XCTAssertEqual(Stats.total(records, kind: .expense, sameDayAs: TestClock.now, calendar: cal), 5_500)
    }

    func testComparison() {
        XCTAssertEqual(Stats.comparison(current: 235_000, previous: 220_000, previousHasRecords: true), .more(15_000))
        XCTAssertEqual(Stats.comparison(current: 100, previous: 300, previousHasRecords: true), .less(200))
        XCTAssertEqual(Stats.comparison(current: 500, previous: 500, previousHasRecords: true), .same)
        XCTAssertEqual(Stats.comparison(current: 500, previous: 0, previousHasRecords: false), .noPrevious)
    }

    func testComparisonSentenceHasNoNegativeNumbers() {
        XCTAssertEqual(MonthComparison.more(15_000).sentence, "比上个月多花了 150 元")
        XCTAssertEqual(MonthComparison.less(20_050).sentence, "比上个月少花了 200.5 元")
        XCTAssertEqual(MonthComparison.same.sentence, "和上个月花得一样多")
        XCTAssertEqual(MonthComparison.noPrevious.sentence, "上个月没有记账，没法比较")
        for c in [MonthComparison.more(1), .less(1), .same, .noPrevious] {
            XCTAssertFalse(c.sentence.contains("-"))
        }
    }

    func testBreakdownSortedByAmount() {
        let b = Stats.breakdown(sample, kind: .expense, month: november, calendar: cal)
        XCTAssertEqual(b.map(\.category), [.groceries, .gifts, .utilities, .medical])
        XCTAssertEqual(b.first?.cents, 120_000)
        XCTAssertEqual(b.first?.count, 2)
    }

    func testBreakdownTieKeepsCategoryOrder() {
        let records = [r(.transport, 10, 11, 3), r(.groceries, 10, 11, 4)]
        XCTAssertEqual(Stats.breakdown(records, kind: .expense, month: november, calendar: cal).map(\.category), [.groceries, .transport])
    }

    func testSummaryAndReadAloud() {
        let s = Stats.summary(sample, month: november, calendar: cal)
        XCTAssertEqual(s.expense, 235_000)
        XCTAssertEqual(s.income, 420_000)
        XCTAssertEqual(s.comparison, .more(15_000))
        XCTAssertEqual(s.topExpense?.category, .groceries)
        XCTAssertEqual(s.recordCount, 6)

        let text = ReadAloud.stats(s, isCurrentMonth: true, budget: .notSet)
        XCTAssertTrue(text.hasPrefix("您这个月一共花了两千三百五十元，买菜花得最多"), text)
        XCTAssertTrue(text.contains("比上个月多花了一百五十元"), text)
        XCTAssertTrue(text.contains("收入一共四千二百元"), text)
    }

    func testSummaryWithoutPreviousMonth() {
        let only = [r(.groceries, 30, 11, 3)]
        let s = Stats.summary(only, month: november, calendar: cal)
        XCTAssertEqual(s.comparison, .noPrevious)
        XCTAssertFalse(ReadAloud.stats(s, isCurrentMonth: true, budget: .notSet).contains("上个月"))
    }

    func testEmptyMonth() {
        let s = Stats.summary([], month: november, calendar: cal)
        XCTAssertEqual(s.expense, 0)
        XCTAssertNil(s.topExpense)
        XCTAssertEqual(ReadAloud.stats(s, isCurrentMonth: true, budget: .notSet), "您这个月还没有记花钱。")
    }

    func testBudget() {
        XCTAssertEqual(Stats.budget(spent: 100, budget: 0), .notSet)
        XCTAssertEqual(Stats.budget(spent: 235_000, budget: 300_000), .within(remaining: 65_000))
        XCTAssertEqual(Stats.budget(spent: 300_000, budget: 300_000), .within(remaining: 0))
        XCTAssertEqual(Stats.budget(spent: 312_000, budget: 300_000), .exceeded(by: 12_000))
        let gentle = ReadAloud.budgetSentence(.exceeded(by: 12_000))
        XCTAssertTrue(gentle.contains("不要紧"), gentle)
    }

    func testGroupByDayNewestFirst() {
        let items = [r(.groceries, 1, 11, 26), r(.meals, 2, 11, 24), r(.phone, 3, 11, 26), r(.daily, 4, 11, 25)]
        let groups = Stats.groupByDay(items, calendar: cal) { $0.date }
        XCTAssertEqual(groups.count, 3)
        XCTAssertEqual(cal.component(.day, from: groups[0].day), 26)
        XCTAssertEqual(groups[0].items.map(\.category), [.groceries, .phone])
        XCTAssertEqual(cal.component(.day, from: groups[2].day), 24)
    }

    func testMonthKey() {
        XCTAssertEqual(MonthKey(year: 2026, month: 1).previous, MonthKey(year: 2025, month: 12))
        XCTAssertEqual(MonthKey(year: 2026, month: 12).next, MonthKey(year: 2027, month: 1))
        XCTAssertEqual(MonthKey(year: 2026, month: 11).title, "2026年11月")
        XCTAssertTrue(MonthKey(year: 2026, month: 10) < MonthKey(year: 2026, month: 11))
    }

    func testHomeReadAloud() {
        let s = ReadAloud.home(todayExpense: 3_550, monthExpense: 235_000, budget: .within(remaining: 65_000), latest: "今天，买菜，支出三十五元五角")
        XCTAssertEqual(s, "您今天花了三十五元五角，这个月一共花了两千三百五十元。这个月的预算还剩六百五十元。最近一笔是：今天，买菜，支出三十五元五角。")
    }
}

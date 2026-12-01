import XCTest
#if canImport(HaoHaoJiZhangCore)
@testable import HaoHaoJiZhangCore
#else
@testable import HaoHaoJiZhang
#endif

final class FormattingTests: XCTestCase {

    // MARK: 金额显示：不写负号、不加逗号

    func testMoneyText() {
        XCTAssertEqual(Money.plain(3_550), "35.5")
        XCTAssertEqual(Money.plain(3_500), "35")
        XCTAssertEqual(Money.plain(3_505), "35.05")
        XCTAssertEqual(Money.plain(0), "0")
        XCTAssertEqual(Money.plain(-3_500), "35")
        XCTAssertEqual(Money.yuan(1_000_000), "10000 元")
        XCTAssertEqual(Money.withKind(.expense, 3_500), "支出 35 元")
        XCTAssertEqual(Money.withKind(.income, 420_000), "收入 4200 元")
        XCTAssertFalse(Money.withKind(.expense, -3_500).contains("-"))
    }

    // MARK: 读法

    func testSpokenIntegers() {
        XCTAssertEqual(SpokenChinese.integer(0), "零")
        XCTAssertEqual(SpokenChinese.integer(10), "十")
        XCTAssertEqual(SpokenChinese.integer(12), "十二")
        XCTAssertEqual(SpokenChinese.integer(20), "二十")
        XCTAssertEqual(SpokenChinese.integer(105), "一百零五")
        XCTAssertEqual(SpokenChinese.integer(110), "一百一十")
        XCTAssertEqual(SpokenChinese.integer(200), "两百")
        XCTAssertEqual(SpokenChinese.integer(1_050), "一千零五十")
        XCTAssertEqual(SpokenChinese.integer(2_350), "两千三百五十")
        XCTAssertEqual(SpokenChinese.integer(10_500), "一万零五百")
        XCTAssertEqual(SpokenChinese.integer(20_000), "两万")
        XCTAssertEqual(SpokenChinese.integer(100_000), "十万")
        XCTAssertEqual(SpokenChinese.integer(100_005), "十万零五")
    }

    func testSpokenAmounts() {
        XCTAssertEqual(SpokenChinese.amount(235_000), "两千三百五十元")
        XCTAssertEqual(SpokenChinese.amount(3_550), "三十五元五角")
        XCTAssertEqual(SpokenChinese.amount(200), "两元")
        XCTAssertEqual(SpokenChinese.amount(3_505), "三十五元零五分")
        XCTAssertEqual(SpokenChinese.amount(50), "五角")
        XCTAssertEqual(SpokenChinese.amount(5), "五分")
        XCTAssertEqual(SpokenChinese.amount(0), "零元")
        XCTAssertEqual(SpokenChinese.amount(1_000_000), "一万元")
    }

    // MARK: 日期

    func testRelativeDayText() {
        let cal = TestClock.calendar
        let now = TestClock.date(2025, 11, 30)        // 星期日
        XCTAssertEqual(DayText.relative(TestClock.date(2025, 11, 30, hour: 8), now: now, calendar: cal), "今天")
        XCTAssertEqual(DayText.relative(TestClock.date(2025, 11, 29), now: now, calendar: cal), "昨天")
        XCTAssertEqual(DayText.relative(TestClock.date(2025, 11, 27), now: now, calendar: cal), "11月27日 星期四")
        XCTAssertEqual(DayText.relative(TestClock.date(2024, 12, 31), now: now, calendar: cal), "2024年12月31日 星期二")
        XCTAssertEqual(DayText.choice(TestClock.date(2025, 11, 28), now: now, calendar: cal), "前天")
    }

    func testClockText() {
        XCTAssertEqual(DayText.clock(hour: 20, minute: 0), "晚上 8 点")
        XCTAssertEqual(DayText.clock(hour: 20, minute: 30), "晚上 8 点半")
        XCTAssertEqual(DayText.clock(hour: 7, minute: 15), "早上 7 点 15 分")
        XCTAssertEqual(DayText.clock(hour: 12, minute: 0), "中午 12 点")
        XCTAssertEqual(DayText.clock(hour: 13, minute: 0), "下午 1 点")
    }

    // MARK: 数字键盘

    func testKeypadTyping() {
        var a = AmountInput()
        a.press(3); a.press(5)
        XCTAssertEqual(a.display, "35")
        XCTAssertEqual(a.cents, 3_500)
        a.pressDot(); a.press(5)
        XCTAssertEqual(a.cents, 3_550)
        XCTAssertFalse(a.pressDot(), "只能有一个小数点")
        a.press(0)
        XCTAssertFalse(a.press(9), "最多两位小数")
        XCTAssertEqual(a.display, "35.50")
    }

    func testKeypadLeadingZero() {
        var a = AmountInput()
        a.press(0); a.press(0); a.press(5)
        XCTAssertEqual(a.display, "5")
        var b = AmountInput()
        b.pressDot(); b.press(5)
        XCTAssertEqual(b.display, "0.5")
        XCTAssertEqual(b.cents, 50)
    }

    func testKeypadBackspaceClearAndLimit() {
        var a = AmountInput()
        for d in [1, 2, 3, 4, 5, 6, 7] { a.press(d) }
        XCTAssertFalse(a.press(8), "最多 7 位整数")
        XCTAssertEqual(a.cents, 123_456_700)
        a.backspace()
        XCTAssertEqual(a.display, "123456")
        a.clear()
        XCTAssertEqual(a.display, "0")
        XCTAssertTrue(a.isEmpty)
        XCTAssertFalse(a.backspace())
    }

    func testKeypadStartsFromExistingAmount() {
        XCTAssertEqual(AmountInput(cents: 3_550).display, "35.5")
        XCTAssertEqual(AmountInput(cents: 0).display, "0")
    }

    func testCategoryLists() {
        XCTAssertEqual(RecordCategory.all(for: .expense).map(\.name),
                       ["买菜", "吃饭", "水电燃气", "话费", "看病买药", "交通", "人情红包", "日用品", "其他"])
        XCTAssertEqual(RecordCategory.all(for: .income).map(\.name), ["退休金", "子女给的", "其他"])
    }
}

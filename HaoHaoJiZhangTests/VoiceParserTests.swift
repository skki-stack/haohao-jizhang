import XCTest
#if canImport(HaoHaoJiZhangCore)
@testable import HaoHaoJiZhangCore
#else
@testable import HaoHaoJiZhang
#endif

/// 语音记账句子解析。参考时间：2026年11月26日 星期四 上午10点（上海时间）。
/// 每条测试是一句老人可能说的话。
final class VoiceParserTests: XCTestCase {

    private func expect(
        _ text: String,
        _ kind: RecordKind,
        _ category: RecordCategory,
        _ yuan: Double?,
        day: (Int, Int, Int) = (2026, 11, 26),
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let r = VoiceParser.parse(text, now: TestClock.now, calendar: TestClock.calendar)
        XCTAssertEqual(r.kind, kind, "收支不对：\(text)", file: file, line: line)
        XCTAssertEqual(r.category, category, "类别不对：\(text)", file: file, line: line)
        let expectedCents = yuan.map { Int(($0 * 100).rounded()) }
        XCTAssertEqual(r.amountCents, expectedCents, "金额不对：\(text)", file: file, line: line)
        let c = TestClock.calendar.dateComponents([.year, .month, .day], from: r.date)
        XCTAssertEqual(c.year, day.0, "年份不对：\(text)", file: file, line: line)
        XCTAssertEqual(c.month, day.1, "月份不对：\(text)", file: file, line: line)
        XCTAssertEqual(c.day, day.2, "日子不对：\(text)", file: file, line: line)
    }

    // MARK: 需求里点名的 4 句

    func test001_买菜三十五块五() { expect("买菜花了三十五块五", .expense, .groceries, 35.5) }
    func test002_昨天医院拿药两百八() { expect("昨天去医院拿药两百八", .expense, .medical, 280, day: (2026, 11, 25)) }
    func test003_退休金四千二() { expect("退休金到了四千二", .income, .pension, 4200) }
    func test004_给孙子红包一千() { expect("给孙子包了个红包一千", .expense, .gifts, 1000) }

    // MARK: 识别结果是阿拉伯数字

    func test005_阿拉伯小数带元() { expect("买菜花了35.5元", .expense, .groceries, 35.5) }
    func test006_阿拉伯块加角() { expect("买菜花了35块5", .expense, .groceries, 35.5) }
    func test007_阿拉伯拿药() { expect("昨天去医院拿药280", .expense, .medical, 280, day: (2026, 11, 25)) }
    func test008_阿拉伯退休金() { expect("退休金到了4200", .income, .pension, 4200) }
    func test009_阿拉伯红包() { expect("给孙子包了个红包1000", .expense, .gifts, 1000) }
    func test010_千分位逗号() { expect("退休金4,200元", .income, .pension, 4200) }
    func test011_全角数字() { expect("买药１００元", .expense, .medical, 100) }
    func test012_一万阿拉伯() { expect("侄子结婚随礼1万", .expense, .gifts, 10000) }

    // MARK: 各种中文数字

    func test013_三块五毛() { expect("买了点水果三块五毛", .expense, .groceries, 3.5) }
    func test014_两块() { expect("坐公交两块", .expense, .transport, 2) }
    func test015_一百二() { expect("买菜一百二", .expense, .groceries, 120) }
    func test016_两千() { expect("交了物业费两千", .expense, .utilities, 2000) }
    func test017_一万() { expect("孙子考上大学包了个红包一万", .expense, .gifts, 10000) }
    func test018_三千零五十() { expect("看病花了三千零五十", .expense, .medical, 3050) }
    func test019_一百零五块() { expect("买药一百零五块", .expense, .medical, 105) }
    func test020_块加毛() { expect("电费一百二十八块六毛", .expense, .utilities, 128.6) }
    func test021_五十() { expect("话费五十", .expense, .phone, 50) }
    func test022_一百块在前() { expect("充了一百块话费", .expense, .phone, 100) }
    func test023_八块五() { expect("早饭花了八块五", .expense, .meals, 8.5) }
    func test024_两百八十块() { expect("吃饭花了两百八十块", .expense, .meals, 280) }
    func test025_十五块() { expect("打车十五块", .expense, .transport, 15) }
    func test026_二十九块九() { expect("洗衣粉二十九块九", .expense, .daily, 29.9) }
    func test027_八毛五() { expect("八毛五买了根葱", .expense, .groceries, 0.85) }
    func test028_五毛() { expect("买菜花了五毛", .expense, .groceries, 0.5) }
    func test029_一万二() { expect("装修花了一万二", .expense, .otherExpense, 12000) }
    func test030_两千五() { expect("买了个轮椅两千五", .expense, .otherExpense, 2500) }
    func test031_一块二() { expect("买馒头一块二", .expense, .groceries, 1.2) }
    func test032_三十五点五元() { expect("买菜三十五点五元", .expense, .groceries, 35.5) }
    func test033_两块半() { expect("坐公交两块半", .expense, .transport, 2.5) }
    func test034_一百多块() { expect("买菜一百多块", .expense, .groceries, 100) }
    func test035_三十五元五角() { expect("买鱼三十五元五角", .expense, .groceries, 35.5) }
    func test036_八毛钱() { expect("买根葱八毛钱", .expense, .groceries, 0.8) }
    func test037_一百块钱的菜() { expect("一百块钱的菜", .expense, .groceries, 100) }
    func test038_两万五() { expect("给孙子买电脑花了两万五", .expense, .otherExpense, 25000) }
    func test039_一万大额() { expect("买菜花了1万", .expense, .groceries, 10000) }
    func test040_三百二() { expect("医保报销了三百二", .income, .otherIncome, 320) }

    // MARK: 量词、时间里的数字不能当成钱

    func test041_一斤肉() { expect("买了一斤肉二十五", .expense, .groceries, 25) }
    func test042_两斤鸡蛋() { expect("买了两斤鸡蛋十二块八", .expense, .groceries, 12.8) }
    func test043_两块肉是量词() { expect("两块肉三十", .expense, .groceries, 30) }
    func test044_几路公交() { expect("坐3路公交车花了2块", .expense, .transport, 2) }
    func test045_几斤苹果() { expect("买了2斤苹果花了15块", .expense, .groceries, 15) }
    func test046_几点钟() { expect("下午3点买菜花了20", .expense, .groceries, 20) }
    func test047_一共() { expect("一共花了五十", .expense, .otherExpense, 50) }
    func test048_一块儿是一起() { expect("跟老伴一块儿吃饭花了八十", .expense, .meals, 80) }

    // MARK: 带日期的说法

    func test049_前天() { expect("前天买菜三十", .expense, .groceries, 30, day: (2026, 11, 24)) }
    func test050_大前天() { expect("大前天交了电费一百", .expense, .utilities, 100, day: (2026, 11, 23)) }
    func test051_三天前() { expect("三天前看病花了五百", .expense, .medical, 500, day: (2026, 11, 23)) }
    func test052_几号() { expect("25号买药八十", .expense, .medical, 80, day: (2026, 11, 25)) }
    func test053_中文几号() { expect("二十号交话费五十", .expense, .phone, 50, day: (2026, 11, 20)) }
    func test054_几月几号() { expect("11月3号吃饭一百", .expense, .meals, 100, day: (2026, 11, 3)) }
    func test055_上个月几号() { expect("上个月28号交水费三十", .expense, .utilities, 30, day: (2026, 10, 28)) }
    func test056_上周三() { expect("上周三打车二十", .expense, .transport, 20, day: (2026, 11, 18)) }
    func test057_星期一() { expect("星期一买菜四十", .expense, .groceries, 40, day: (2026, 11, 23)) }
    func test058_周六还没到算上周() { expect("周六买菜四十", .expense, .groceries, 40, day: (2026, 11, 21)) }
    func test059_昨天晚上() { expect("昨天晚上吃饭花了六十八", .expense, .meals, 68, day: (2026, 11, 25)) }
    func test060_几号还没到算上个月() { expect("28号买菜十块", .expense, .groceries, 10, day: (2026, 10, 28)) }
    func test061_今天() { expect("今天买菜三十", .expense, .groceries, 30) }
    func test062_上星期天() { expect("上星期天随礼五百", .expense, .gifts, 500, day: (2026, 11, 22)) }
    func test063_昨儿个() { expect("昨儿个买药二十", .expense, .medical, 20, day: (2026, 11, 25)) }
    func test064_一个星期前() { expect("一个星期前交了燃气费一百", .expense, .utilities, 100, day: (2026, 11, 19)) }

    // MARK: 收入的各种说法

    func test065_退休金到账() { expect("退休金到账4200元", .income, .pension, 4200) }
    func test066_养老金() { expect("养老金发了三千八", .income, .pension, 3800) }
    func test067_儿子给了我() { expect("儿子给了我两千", .income, .fromChildren, 2000) }
    func test068_女儿转了() { expect("女儿转了一千块钱", .income, .fromChildren, 1000) }
    func test069_闺女给的() { expect("闺女给的生活费五百", .income, .fromChildren, 500) }
    func test070_孙子给我红包() { expect("孙子给我发了个红包二百", .income, .fromChildren, 200) }
    func test071_儿子孝敬() { expect("儿子孝敬了一千", .income, .fromChildren, 1000) }
    func test072_女儿零花钱() { expect("女儿给了五百块零花钱", .income, .fromChildren, 500) }
    func test073_卖废品() { expect("卖废品挣了十二块", .income, .otherIncome, 12) }
    func test074_收到红包() { expect("收到红包两百", .income, .otherIncome, 200) }
    func test075_利息() { expect("银行利息到了一百零八块", .income, .otherIncome, 108) }

    // MARK: 其他口语说法

    func test076_燃气费() { expect("交燃气费一百", .expense, .utilities, 100) }
    func test077_水费() { expect("交水费三十六块", .expense, .utilities, 36) }
    func test078_卫生纸() { expect("买卫生纸花了三十", .expense, .daily, 30) }
    func test079_孙子过生日() { expect("孙子过生日给了五百", .expense, .gifts, 500) }
    func test080_给老伴买衣服() { expect("给老伴买了件衣服三百", .expense, .daily, 300) }
    func test081_钱在类别前() { expect("交了三百块的暖气费", .expense, .utilities, 300) }
    func test082_体检() { expect("体检花了两百五十块", .expense, .medical, 250) }
    func test083_带标点和空格() { expect("买菜， 花了 35 块。", .expense, .groceries, 35) }

    // MARK: 没说钱数

    func test084_没说钱数() {
        let r = VoiceParser.parse("买菜", now: TestClock.now, calendar: TestClock.calendar)
        XCTAssertNil(r.amountCents)
        XCTAssertEqual(r.category, .groceries)
    }

    func test085_闲聊() {
        let r = VoiceParser.parse("今天天气不错", now: TestClock.now, calendar: TestClock.calendar)
        XCTAssertNil(r.amountCents)
        XCTAssertTrue(r.categoryIsFallback)
    }

    func test086_没说日子就是今天() {
        let r = VoiceParser.parse("买菜三十", now: TestClock.now, calendar: TestClock.calendar)
        XCTAssertFalse(r.dateWasSpoken)
        let r2 = VoiceParser.parse("昨天买菜三十", now: TestClock.now, calendar: TestClock.calendar)
        XCTAssertTrue(r2.dateWasSpoken)
    }

    func test087_确认卡片朗读() {
        let r = VoiceParser.parse("买菜花了三十五块五", now: TestClock.now, calendar: TestClock.calendar)
        let s = ReadAloud.voiceConfirm(r, now: TestClock.now, calendar: TestClock.calendar)
        XCTAssertTrue(s.hasPrefix("我听到的是：今天，买菜，支出三十五元五角。"), s)
    }
}

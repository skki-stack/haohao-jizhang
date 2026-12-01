import XCTest
#if canImport(HaoHaoJiZhangCore)
@testable import HaoHaoJiZhangCore
#else
@testable import HaoHaoJiZhang
#endif

final class ChineseNumberTests: XCTestCase {
    private func v(_ s: String) -> Double? {
        ChineseNumber.value(s).map { NSDecimalNumber(decimal: $0).doubleValue }
    }

    func testBasicNumbers() {
        XCTAssertEqual(v("十"), 10)
        XCTAssertEqual(v("十五"), 15)
        XCTAssertEqual(v("二十"), 20)
        XCTAssertEqual(v("三十五"), 35)
        XCTAssertEqual(v("两"), 2)
        XCTAssertEqual(v("一百"), 100)
        XCTAssertEqual(v("一千"), 1000)
        XCTAssertEqual(v("两千"), 2000)
        XCTAssertEqual(v("一万"), 10000)
        XCTAssertEqual(v("十万"), 100000)
    }

    func testColloquialShortForms() {
        XCTAssertEqual(v("一百二"), 120)
        XCTAssertEqual(v("两百八"), 280)
        XCTAssertEqual(v("三百五"), 350)
        XCTAssertEqual(v("四千二"), 4200)
        XCTAssertEqual(v("一千一"), 1100)
        XCTAssertEqual(v("一万二"), 12000)
        XCTAssertEqual(v("两万五"), 25000)
        XCTAssertEqual(v("一千二百五"), 1250)
        XCTAssertEqual(v("一亿二"), 120_000_000)
    }

    func testZeros() {
        XCTAssertEqual(v("一百零五"), 105)
        XCTAssertEqual(v("一千零五"), 1005)
        XCTAssertEqual(v("一千零五十"), 1050)
        XCTAssertEqual(v("三千零五十"), 3050)
        XCTAssertEqual(v("两百零八"), 208)
        XCTAssertEqual(v("一万零八百"), 10800)
    }

    func testFullForms() {
        XCTAssertEqual(v("两百八十"), 280)
        XCTAssertEqual(v("一千二百五十"), 1250)
        XCTAssertEqual(v("一万二千"), 12000)
        XCTAssertEqual(v("壹佰"), 100)
    }

    func testMixedArabic() {
        XCTAssertEqual(v("35"), 35)
        XCTAssertEqual(v("35.5"), 35.5)
        XCTAssertEqual(v("4千2"), 4200)
        XCTAssertEqual(v("1万"), 10000)
        XCTAssertEqual(v("1万2"), 12000)
        XCTAssertEqual(v("1.5万"), 15000)
        XCTAssertEqual(v("两百80"), 280)
        XCTAssertEqual(v("一二三"), 123)
    }

    func testInvalid() {
        XCTAssertNil(v(""))
        XCTAssertNil(v("百"))
        XCTAssertNil(v("买菜"))
        XCTAssertNil(v("万"))
    }

    func testMoneyUnits() {
        func m(_ s: String) -> Double? { VoiceParser.moneyValue(s).map { NSDecimalNumber(decimal: $0).doubleValue } }
        XCTAssertEqual(m("三十五块五"), 35.5)
        XCTAssertEqual(m("三块五毛"), 3.5)
        XCTAssertEqual(m("三块五毛五"), 3.55)
        XCTAssertEqual(m("八毛五"), 0.85)
        XCTAssertEqual(m("五毛"), 0.5)
        XCTAssertEqual(m("一块二毛五"), 1.25)
        XCTAssertEqual(m("十块零五毛"), 10.5)
        XCTAssertEqual(m("三块零五分"), 3.05)
        XCTAssertEqual(m("两块半"), 2.5)
        XCTAssertEqual(m("三十五点五"), 35.5)
        XCTAssertEqual(m("零点五"), 0.5)
        XCTAssertEqual(m("一点五万"), 15000)
        XCTAssertEqual(m("35块50"), 35.5)
        XCTAssertEqual(m("三十五元五角"), 35.5)
    }
}

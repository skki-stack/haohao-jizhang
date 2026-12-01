import Foundation

/// 金额一律用「分」（Int）保存，避免小数误差。
enum Money {
    /// 超过（含）1 万元时，要再问一次「是 10000 元吗？」
    static let bigAmountThreshold = 1_000_000

    /// 3550 → "35.5"，3500 → "35"，3505 → "35.05"。不加千分位逗号，也从不写负号。
    static func plain(_ cents: Int) -> String {
        let value = abs(cents)
        let yuan = value / 100
        let fen = value % 100
        if fen == 0 { return "\(yuan)" }
        if fen % 10 == 0 { return "\(yuan).\(fen / 10)" }
        return "\(yuan)." + (fen < 10 ? "0\(fen)" : "\(fen)")
    }

    /// "35.5 元"
    static func yuan(_ cents: Int) -> String { "\(plain(cents)) 元" }

    /// "支出 35.5 元"——用文字说明收支，不用正负号
    static func withKind(_ kind: RecordKind, _ cents: Int) -> String { "\(kind.title) \(yuan(cents))" }

    /// Decimal 元 → 分（四舍五入）。负数、太大或不是数字时返回 nil。
    static func cents(fromYuan value: Decimal) -> Int? {
        let d = NSDecimalNumber(decimal: value).doubleValue
        guard d.isFinite, d >= 0, d < 100_000_000_000 else { return nil }
        return Int((d * 100).rounded())
    }
}

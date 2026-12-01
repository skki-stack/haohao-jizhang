import Foundation

/// 把中文数字（也可以夹着阿拉伯数字）变成数值。
/// 支持：三十五、两百八（=280）、四千二（=4200）、一万二（=12000）、三千零五十、
/// 一百零五、4千2、1.5万、1万2、十、两、壹佰 等。
enum ChineseNumber {
    static let digitValues: [Character: Int] = [
        "零": 0, "〇": 0, "○": 0,
        "一": 1, "壹": 1, "幺": 1,
        "二": 2, "贰": 2, "两": 2, "俩": 2,
        "三": 3, "叁": 3,
        "四": 4, "肆": 4,
        "五": 5, "伍": 5,
        "六": 6, "陆": 6,
        "七": 7, "柒": 7,
        "八": 8, "捌": 8,
        "九": 9, "玖": 9,
    ]

    static let unitValues: [Character: Int] = [
        "十": 10, "拾": 10,
        "百": 100, "佰": 100,
        "千": 1000, "仟": 1000,
        "万": 10000, "萬": 10000,
        "亿": 100_000_000,
    ]

    private enum Token {
        case number(Decimal)
        case zero
        case unit(Int)
    }

    /// 单个数字字符的值（阿拉伯数字或中文数字），不是数字返回 nil
    static func digit(_ c: Character) -> Int? {
        if let v = c.asciiDigitValue { return v }
        return digitValues[c]
    }

    /// 是不是能出现在数字里的字（数字或十百千万亿）
    static func isNumeralCharacter(_ c: Character) -> Bool {
        c.asciiDigitValue != nil || digitValues[c] != nil || unitValues[c] != nil
    }

    private static func tokenize(_ text: String) -> [Token]? {
        var tokens: [Token] = []
        var arabic = ""

        func flushArabic() -> Bool {
            guard !arabic.isEmpty else { return true }
            var s = arabic
            arabic = ""
            while s.hasSuffix(".") { s.removeLast() }
            if s.hasPrefix(".") { s = "0" + s }
            guard !s.isEmpty, let d = Decimal(string: s) else { return false }
            tokens.append(.number(d))
            return true
        }

        for c in text {
            if c.asciiDigitValue != nil || c == "." {
                arabic.append(c)
                continue
            }
            guard flushArabic() else { return nil }
            if c == "零" || c == "〇" || c == "○" {
                tokens.append(.zero)
            } else if let d = digitValues[c] {
                tokens.append(.number(Decimal(d)))
            } else if let u = unitValues[c] {
                tokens.append(.unit(u))
            } else {
                return nil
            }
        }
        guard flushArabic() else { return nil }
        return tokens
    }

    /// 数值；认不出来返回 nil
    static func value(_ text: String) -> Decimal? {
        guard let tokens = tokenize(text), !tokens.isEmpty else { return nil }
        var high = Decimal(0)        // 「亿」以上
        var mid = Decimal(0)         // 「万」那一段
        var low = Decimal(0)         // 「万」以下
        var pending: Decimal? = nil  // 还没配上单位的数字
        var lastUnit = 0
        var zeroSeen = false

        for token in tokens {
            switch token {
            case .number(let d):
                if let p = pending {
                    pending = p * 10 + d     // 「一二三」这样一个一个念的数字
                } else {
                    pending = d
                }
            case .zero:
                if let p = pending {
                    low += p
                    pending = nil
                }
                zeroSeen = true
            case .unit(let u):
                switch u {
                case 10, 100, 1000:
                    let n: Decimal
                    if let p = pending {
                        n = p
                    } else if u == 10 {
                        n = 1                // 「十五」=15
                    } else {
                        return nil           // 「百」「千」前面一定要有数
                    }
                    low += n * Decimal(u)
                    pending = nil
                case 10000:
                    if let p = pending {
                        low += p
                        pending = nil
                    }
                    guard low > 0 else { return nil }
                    mid += low * 10000
                    low = 0
                default:
                    if let p = pending {
                        low += p
                        pending = nil
                    }
                    let section = mid + low
                    guard section > 0 else { return nil }
                    high += section * 100_000_000
                    mid = 0
                    low = 0
                }
                lastUnit = u
                zeroSeen = false
            }
        }

        if let p = pending {
            // 「两百八」= 280、「四千二」= 4200、「一万二」= 12000：
            // 单位后面直接跟一个数字（中间没有「零」），这个数字落在下一位上。
            if !zeroSeen, lastUnit >= 100, p < 10 {
                low += p * Decimal(lastUnit / 10)
            } else {
                low += p
            }
        }
        return high + mid + low
    }

    /// 整数值（有小数时返回 nil）
    static func intValue(_ text: String) -> Int? {
        guard let v = value(text) else { return nil }
        let d = NSDecimalNumber(decimal: v).doubleValue
        guard d.isFinite, d >= 0, d < 1e15, d == d.rounded() else { return nil }
        return Int(d)
    }
}

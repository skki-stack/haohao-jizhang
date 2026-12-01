import Foundation

/// 把数字变成中文读法，给「读给我听」用：2350 → 「两千三百五十」。
enum SpokenChinese {
    static let digits = ["零", "一", "二", "三", "四", "五", "六", "七", "八", "九"]

    /// 整数读法：10 → 十，105 → 一百零五，2350 → 两千三百五十，10500 → 一万零五百
    static func integer(_ number: Int) -> String {
        if number == 0 { return "零" }
        var n = abs(number)
        var sections: [Int] = []          // 每 4 位一段，从低到高
        while n > 0 {
            sections.append(n % 10000)
            n /= 10000
        }
        let sectionUnits = ["", "万", "亿", "万亿"]
        var result = ""
        var zeroBetween = false
        for i in stride(from: sections.count - 1, through: 0, by: -1) {
            let s = sections[i]
            if s == 0 {
                if !result.isEmpty { zeroBetween = true }
                continue
            }
            if !result.isEmpty && (zeroBetween || s < 1000) {
                result += "零"
            }
            result += section(s, isLeading: result.isEmpty, beforeBigUnit: i > 0)
            result += sectionUnits[min(i, sectionUnits.count - 1)]
            zeroBetween = false
        }
        return result
    }

    /// 1~9999 的读法
    private static func section(_ s: Int, isLeading: Bool, beforeBigUnit: Bool) -> String {
        let q = s / 1000
        let b = (s / 100) % 10
        let t = (s / 10) % 10
        let o = s % 10
        var out = ""
        var zeroPending = false

        // 「两」只用在整个数的第一位：200 读「两百」、2350 读「两千三百五十」，4200 读「四千二百」
        if q > 0 { out += (q == 2 && isLeading ? "两" : digits[q]) + "千" }

        if b > 0 {
            out += (b == 2 && isLeading && out.isEmpty ? "两" : digits[b]) + "百"
        } else if q > 0 && (t > 0 || o > 0) {
            zeroPending = true
        }

        if t > 0 {
            if zeroPending { out += "零"; zeroPending = false }
            if t == 1 && out.isEmpty && isLeading {
                out += "十"
            } else {
                out += digits[t] + "十"
            }
        } else if (q > 0 || b > 0) && o > 0 {
            zeroPending = true
        }

        if o > 0 {
            if zeroPending { out += "零" }
            if out.isEmpty && o == 2 && beforeBigUnit {
                out += "两"
            } else {
                out += digits[o]
            }
        }
        return out
    }

    /// 金额读法：3550 → 三十五元五角，200 → 两元，3505 → 三十五元零五分，235000 → 两千三百五十元
    static func amount(_ cents: Int) -> String {
        let c = abs(cents)
        let yuan = c / 100
        let jiao = (c / 10) % 10
        let fen = c % 10
        var s = ""
        if yuan > 0 {
            s += (yuan == 2 ? "两" : integer(yuan)) + "元"
        }
        if jiao > 0 {
            s += (jiao == 2 ? "两" : digits[jiao]) + "角"
        } else if fen > 0 && yuan > 0 {
            s += "零"
        }
        if fen > 0 {
            s += (fen == 2 ? "两" : digits[fen]) + "分"
        }
        return s.isEmpty ? "零元" : s
    }
}

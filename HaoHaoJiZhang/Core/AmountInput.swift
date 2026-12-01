import Foundation

/// 自己画的数字键盘背后的逻辑：最多 7 位整数、2 位小数，不会出现「0035」这种写法。
struct AmountInput: Equatable {
    static let maxIntegerDigits = 7
    static let maxDecimalDigits = 2

    private(set) var text: String = ""

    init() {}

    init(cents: Int) {
        if cents > 0 { text = Money.plain(cents) }
    }

    /// 屏幕上显示的数字，空的时候显示 0
    var display: String { text.isEmpty ? "0" : text }

    var isEmpty: Bool { cents == 0 }

    /// 按数字键。按不进去（位数满了）时返回 false，界面可以提示一下。
    @discardableResult
    mutating func press(_ digit: Int) -> Bool {
        guard (0...9).contains(digit) else { return false }
        if let dot = text.firstIndex(of: ".") {
            let decimals = text.distance(from: dot, to: text.endIndex) - 1
            guard decimals < Self.maxDecimalDigits else { return false }
            text += String(digit)
            return true
        }
        if text == "0" {
            text = String(digit)
            return true
        }
        guard text.count < Self.maxIntegerDigits else { return false }
        if text.isEmpty && digit == 0 {
            text = "0"
            return true
        }
        text += String(digit)
        return true
    }

    /// 按小数点
    @discardableResult
    mutating func pressDot() -> Bool {
        guard !text.contains(".") else { return false }
        text = text.isEmpty ? "0." : text + "."
        return true
    }

    /// 退格：删掉最后一个字
    @discardableResult
    mutating func backspace() -> Bool {
        guard !text.isEmpty else { return false }
        text.removeLast()
        return true
    }

    /// 清空
    mutating func clear() {
        text = ""
    }

    /// 换算成「分」
    var cents: Int {
        guard !text.isEmpty else { return 0 }
        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        let yuan = Int(parts.first ?? "") ?? 0
        var fen = 0
        if parts.count > 1 {
            var decimals = String(parts[1])
            while decimals.count < 2 { decimals += "0" }
            fen = Int(decimals.prefix(2)) ?? 0
        }
        return yuan * 100 + fen
    }
}

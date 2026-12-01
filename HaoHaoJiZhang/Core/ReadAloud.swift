import Foundation

/// 「读给我听」朗读的文字，都用大白话、金额读成中文。
enum ReadAloud {
    static func money(_ cents: Int) -> String { SpokenChinese.amount(cents) }

    /// 一笔记录：「今天，买菜，支出三十五元五角」
    static func record(kind: RecordKind, category: RecordCategory, cents: Int, dayText: String) -> String {
        "\(dayText)，\(category.name)，\(kind.title)\(money(cents))"
    }

    static func budgetSentence(_ status: BudgetStatus) -> String {
        switch status {
        case .notSet:
            return ""
        case .within(let remaining):
            return remaining == 0 ? "这个月的预算刚好用完。" : "这个月的预算还剩\(money(remaining))。"
        case .exceeded(let over):
            return "这个月比预算多花了\(money(over))，不要紧，往后留意一下就好。"
        }
    }

    /// 首页
    static func home(todayExpense: Int, monthExpense: Int, budget: BudgetStatus, latest: String?) -> String {
        var s = todayExpense > 0 ? "您今天花了\(money(todayExpense))" : "您今天还没有记花钱"
        s += "，这个月一共花了\(money(monthExpense))。"
        s += budgetSentence(budget)
        if let latest {
            s += "最近一笔是：\(latest)。"
        } else {
            s += "还没有记过账，点「记一笔支出」就能开始。"
        }
        return s
    }

    /// 统计页，例如「您这个月一共花了两千三百五十元，买菜花得最多，花了八百二十元。比上个月多花了一百五十元。」
    static func stats(_ summary: MonthSummary, isCurrentMonth: Bool, budget: BudgetStatus) -> String {
        let monthWord = isCurrentMonth ? "这个月" : summary.month.monthName
        var s: String
        if summary.expense > 0 {
            s = "您\(monthWord)一共花了\(money(summary.expense))"
            if let top = summary.topExpense {
                s += "，\(top.category.name)花得最多，花了\(money(top.cents))"
            }
            s += "。"
            switch summary.comparison {
            case .more(let d): s += "比上个月多花了\(money(d))。"
            case .less(let d): s += "比上个月少花了\(money(d))。"
            case .same: s += "和上个月花得一样多。"
            case .noPrevious: break
            }
        } else {
            s = "您\(monthWord)还没有记花钱。"
        }
        if summary.income > 0 {
            s += "收入一共\(money(summary.income))。"
        }
        if isCurrentMonth {
            s += budgetSentence(budget)
        }
        return s
    }

    /// 账本：读最近两天
    static func ledger(days: [(dayText: String, lines: [String])]) -> String {
        guard !days.isEmpty else { return "账本里还没有记录。回到「记账」页，点「记一笔支出」就能记。" }
        var s = ""
        for day in days.prefix(2) {
            s += "\(day.dayText)记了\(day.lines.count)笔："
            s += day.lines.prefix(5).joined(separator: "；")
            if day.lines.count > 5 { s += "；还有\(day.lines.count - 5)笔" }
            s += "。"
        }
        s += "要改哪一笔，就点哪一笔。"
        return s
    }

    /// 说话记账的确认
    static func voiceConfirm(_ result: VoiceParseResult, now: Date, calendar: Calendar) -> String {
        guard let cents = result.amountCents else {
            return "没听清多少钱。请点「重新说」，再说一次，比如：买菜花了三十五块。"
        }
        let day = DayText.choice(result.date, now: now, calendar: calendar)
        return "我听到的是：" + record(kind: result.kind, category: result.category, cents: cents, dayText: day)
            + "。对的话请点「对，记下来」，不对请点「不对，重新说」。"
    }
}

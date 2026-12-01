import Foundation

/// 从一句话里听出来的内容
struct VoiceParseResult: Equatable {
    /// 识别出来的原话
    var text: String
    var kind: RecordKind
    var category: RecordCategory
    /// 金额（分）；没听出来是 nil
    var amountCents: Int?
    /// 那一天的中午 12 点
    var date: Date
    /// 这句话里有没有说日子（没说就是今天）
    var dateWasSpoken: Bool
    /// 没认出是什么类别，先记成「其他」
    var categoryIsFallback: Bool
}

/// 语音记账的句子解析：「买菜花了三十五块五」→ 支出 / 今天 / 买菜 / 35.5
enum VoiceParser {
    static let separator: Character = "|"

    static func parse(_ raw: String, now: Date = Date(), calendar: Calendar = .app) -> VoiceParseResult {
        let normalized = normalize(raw)
        let (kind, category, fallback) = classify(normalized)
        var chars = Array(normalized)
        let spokenDay = extractDate(&chars, now: now, calendar: calendar)
        let amount = extractAmount(chars)
        return VoiceParseResult(
            text: raw,
            kind: kind,
            category: category,
            amountCents: amount,
            date: DayMath.noon(of: spokenDay ?? now, calendar: calendar),
            dateWasSpoken: spokenDay != nil,
            categoryIsFallback: fallback
        )
    }

    // MARK: - 规范化

    /// 全角数字变半角、去掉标点和空格、「块钱」统一成「块」
    static func normalize(_ raw: String) -> String {
        let source: [Character] = raw.map { ch in
            guard ch.unicodeScalars.count == 1, let v = ch.unicodeScalars.first?.value else { return ch }
            if (0xFF10...0xFF19).contains(v), let s = Unicode.Scalar(v - 0xFF10 + 0x30) { return Character(s) }
            if v == 0xFF0E { return "." }
            return ch
        }
        var out: [Character] = []
        for i in source.indices {
            let c = source[i]
            let prevIsDigit = i > 0 && source[i - 1].asciiDigitValue != nil
            let nextIsDigit = i + 1 < source.count && source[i + 1].asciiDigitValue != nil
            if c == "," {
                if prevIsDigit && nextIsDigit { continue }          // 4,200 → 4200
                out.append(separator)
                continue
            }
            if c == "." {
                out.append(prevIsDigit && nextIsDigit ? "." : separator)
                continue
            }
            if c.isWhitespace {
                if prevIsDigit && nextIsDigit { out.append(separator) }
                continue
            }
            if c == "¥" || c == "￥" { continue }
            if c.isPunctuation || c.isSymbol {
                out.append(separator)
                continue
            }
            out.append(c)
        }
        var s = String(out)
        let replacements: [(String, String)] = [
            ("块儿钱", "块"), ("块钱", "块"), ("元钱", "元"), ("毛钱", "毛"), ("角钱", "角"),
            ("人民币", ""), ("圆", "元"),
        ]
        for (a, b) in replacements {
            s = s.replacingOccurrences(of: a, with: b)
        }
        return s
    }

    // MARK: - 收支和类别

    static let childWords = [
        "儿子", "女儿", "闺女", "姑娘", "孩子", "子女", "儿女", "儿媳妇", "儿媳", "女婿",
        "孙子", "孙女", "外孙女", "外孙", "老大", "老二", "老三", "娃",
    ]
    static let childGivePhrases = [
        "给我", "给了", "给的", "给俺", "给咱", "给钱", "给红包", "给生活费", "给零花钱",
        "打来", "打钱", "打给我", "转来", "转了", "转给我", "转账", "发来", "发了", "发红包", "发给我",
        "寄来", "寄了", "汇来", "汇了", "送来", "送了", "孝敬", "塞了", "塞给我",
    ]
    static let pensionWords = ["退休金", "养老金", "退休工资", "退休费", "养老钱", "离休费", "离休金", "退休的钱"]
    static let strongIncomeWords = [
        "利息", "分红", "报销", "退款", "退钱", "中奖", "奖金", "补贴", "补助", "津贴", "租金", "返现", "收入",
    ]
    static let weakIncomeWords = [
        "收到", "收了", "到账", "进账", "入账", "赚了", "挣了", "赚", "挣", "卖了", "卖掉", "卖", "抢了", "捡了",
        "工资", "退了", "领了",
    ]
    static let expenseCues = [
        "花了", "花", "买", "交", "缴", "付", "充", "打车", "坐", "吃", "包了", "随", "送", "请", "看病", "拿药", "给",
    ]

    /// 每个支出类别的关键词和分量；分高的胜出，同分时谁先出现算谁
    static let expenseKeywords: [(RecordCategory, [(String, Int)])] = [
        (.groceries, [
            ("买菜", 6), ("菜市场", 6), ("菜场", 6), ("菜钱", 6), ("早市", 4), ("蔬菜", 4), ("青菜", 4), ("白菜", 4),
            ("猪肉", 4), ("牛肉", 4), ("羊肉", 4), ("五花肉", 4), ("排骨", 4), ("鸡蛋", 4), ("鸭蛋", 3), ("水果", 4),
            ("苹果", 3), ("香蕉", 3), ("橘子", 3), ("西瓜", 3), ("葡萄", 3), ("大米", 4), ("面粉", 4), ("挂面", 3),
            ("粮油", 4), ("食用油", 4), ("花生油", 4), ("豆腐", 3), ("西红柿", 3), ("番茄", 3), ("土豆", 3),
            ("黄瓜", 3), ("萝卜", 3), ("茄子", 3), ("馒头", 3), ("葱", 2), ("姜", 2), ("蒜", 2), ("鸡", 2), ("鱼", 2),
            ("虾", 2), ("肉", 2), ("菜", 1), ("米", 1), ("油", 1), ("面", 1), ("蛋", 1),
        ]),
        (.meals, [
            ("吃饭", 6), ("饭钱", 6), ("饭馆", 6), ("饭店", 6), ("餐馆", 6), ("餐厅", 6), ("下馆子", 6), ("点菜", 5),
            ("早饭", 6), ("早餐", 6), ("早点", 4), ("午饭", 6), ("午餐", 6), ("中饭", 6), ("晚饭", 6), ("晚餐", 6),
            ("外卖", 6), ("快餐", 6), ("食堂", 6), ("面馆", 6), ("聚餐", 6), ("请客", 5), ("小吃", 4), ("包子", 4),
            ("馄饨", 4), ("饺子", 3), ("面条", 3), ("豆浆", 3), ("油条", 3), ("早茶", 4), ("喝酒", 3), ("吃了", 2),
            ("饭", 2),
        ]),
        (.utilities, [
            ("水电燃气", 7), ("水电费", 7), ("水电", 6), ("水费", 6), ("电费", 6), ("燃气", 6), ("煤气", 6),
            ("天然气", 6), ("液化气", 6), ("暖气", 6), ("取暖费", 6), ("供暖", 6), ("物业费", 5), ("物业", 4),
            ("电钱", 5), ("水钱", 5),
        ]),
        (.phone, [
            ("话费", 7), ("电话费", 7), ("手机费", 7), ("宽带", 6), ("网费", 6), ("流量", 5), ("电话卡", 5), ("手机卡", 5),
        ]),
        (.medical, [
            ("看病", 7), ("拿药", 7), ("买药", 7), ("开药", 7), ("医院", 6), ("药店", 6), ("药房", 6), ("挂号", 6),
            ("门诊", 6), ("住院", 6), ("体检", 6), ("打针", 6), ("输液", 6), ("吊瓶", 6), ("看牙", 6), ("补牙", 6),
            ("牙医", 6), ("诊所", 6), ("卫生院", 6), ("降压药", 6), ("降糖药", 6), ("中药", 5), ("西药", 5),
            ("膏药", 5), ("医生", 4), ("拍片", 4), ("理疗", 4), ("检查", 3), ("药", 3), ("病", 2),
        ]),
        (.transport, [
            ("打车", 7), ("出租车", 7), ("的士", 6), ("滴滴", 6), ("公交", 7), ("地铁", 7), ("公共汽车", 7),
            ("坐车", 6), ("车费", 7), ("路费", 6), ("过路费", 6), ("火车", 6), ("高铁", 6), ("动车", 6), ("飞机", 6),
            ("机票", 6), ("车票", 6), ("大巴", 6), ("加油", 6), ("油费", 6), ("停车", 6), ("三轮", 5), ("摩的", 5),
            ("交通", 6),
        ]),
        (.gifts, [
            ("红包", 7), ("随礼", 7), ("礼金", 7), ("份子", 7), ("人情", 7), ("压岁钱", 7), ("礼钱", 7), ("上礼", 7),
            ("贺礼", 7), ("喜酒", 6), ("满月", 5), ("白事", 6), ("丧事", 6), ("寿宴", 6), ("送礼", 6), ("礼物", 5),
            ("生日", 3), ("包了", 3), ("随了", 4),
        ]),
        (.daily, [
            ("日用品", 7), ("日用", 6), ("纸巾", 6), ("卫生纸", 6), ("手纸", 6), ("洗衣粉", 6), ("洗衣液", 6),
            ("洗洁精", 6), ("牙膏", 6), ("牙刷", 6), ("毛巾", 6), ("肥皂", 6), ("香皂", 6), ("洗发水", 6),
            ("沐浴露", 6), ("垃圾袋", 6), ("衣服", 5), ("鞋", 5), ("袜子", 5), ("被子", 5), ("床单", 5), ("电池", 5),
            ("灯泡", 5), ("理发", 5), ("剪头", 5), ("剪发", 5), ("锅", 3), ("小卖部", 3), ("超市", 1),
        ]),
    ]

    static func classify(_ text: String) -> (RecordKind, RecordCategory, Bool) {
        if childGives(text) || text.contains("子女给") || text.contains("孝敬") {
            return (.income, .fromChildren, false)
        }
        if pensionWords.contains(where: { text.contains($0) }) {
            return (.income, .pension, false)
        }
        if strongIncomeWords.contains(where: { text.contains($0) }) {
            return (.income, .otherIncome, false)
        }
        if weakIncomeWords.contains(where: { text.contains($0) })
            && !expenseCues.contains(where: { text.contains($0) }) {
            return (.income, .otherIncome, false)
        }
        if let category = bestExpenseCategory(text) {
            return (.expense, category, false)
        }
        return (.expense, .otherExpense, true)
    }

    /// 「儿子给了我两千」「女儿转了一千」算收入；「给孙子包红包」是自己给出去，不算
    static func childGives(_ text: String) -> Bool {
        let chars = Array(text)
        let recipientMarks: Set<Character> = ["给", "帮", "替", "为", "跟", "和", "陪", "带", "同"]
        for word in childWords {
            var from = 0
            while let r = find(word, in: chars, from: from) {
                from = r.upperBound
                if r.lowerBound > 0, recipientMarks.contains(chars[r.lowerBound - 1]) { continue }
                var k = r.upperBound
                if k < chars.count, chars[k] == "们" { k += 1 }
                if k < chars.count, chars[k] == "又" || chars[k] == "也" || chars[k] == "刚" { k += 1 }
                let rest = String(chars[k..<chars.count])
                if let phrase = childGivePhrases.first(where: { rest.hasPrefix($0) }) {
                    let tail = rest.dropFirst(phrase.count)
                    if tail.hasPrefix("电话") || tail.hasPrefix("个电话") || tail.hasPrefix("视频") || tail.hasPrefix("个视频") {
                        continue
                    }
                    return true
                }
                if rest.hasPrefix("给"), let next = rest.dropFirst().first, ChineseNumber.digit(next) != nil {
                    return true
                }
            }
        }
        return false
    }

    static func bestExpenseCategory(_ text: String) -> RecordCategory? {
        var best: (category: RecordCategory, score: Int, first: Int)? = nil
        for (category, words) in expenseKeywords {
            var score = 0
            var first = Int.max
            for (word, weight) in words {
                if let r = text.range(of: word) {
                    score += weight
                    first = min(first, text.distance(from: text.startIndex, to: r.lowerBound))
                }
            }
            guard score > 0 else { continue }
            if let b = best {
                if score > b.score || (score == b.score && first < b.first) {
                    best = (category, score, first)
                }
            } else {
                best = (category, score, first)
            }
        }
        return best?.category
    }

    // MARK: - 日期

    static let fixedDayWords: [(String, Int)] = [
        ("大前天", -3), ("大前儿", -3),
        ("前天", -2), ("前儿", -2), ("前日", -2),
        ("昨天", -1), ("昨儿", -1), ("昨日", -1), ("昨晚", -1), ("昨早", -1),
        ("今天", 0), ("今儿", 0), ("今日", 0), ("今早", 0), ("今晚", 0),
    ]
    /// 周一=0 … 周日=6
    static let weekdayIndex: [Character: Int] = ["一": 0, "二": 1, "三": 2, "四": 3, "五": 4, "六": 5, "日": 6, "天": 6]

    /// 找出句子里的日子，并把这几个字抹掉（免得「27号」被当成 27 元）
    static func extractDate(_ chars: inout [Character], now: Date, calendar: Calendar) -> Date? {
        let today = calendar.startOfDay(for: now)
        func shifted(_ days: Int) -> Date {
            calendar.date(byAdding: .day, value: days, to: today) ?? today
        }

        // 今天、昨天、前天、大前天
        for (word, offset) in fixedDayWords {
            if let r = find(word, in: chars) {
                blank(&chars, r)
                return shifted(offset)
            }
        }

        // 三天前
        for suffix in ["天以前", "天之前", "天前"] {
            if let r = find(suffix, in: chars), let run = numeralRun(endingAt: r.lowerBound, in: chars),
               (1...366).contains(run.value) {
                blank(&chars, run.start..<r.upperBound)
                return shifted(-run.value)
            }
        }

        // 两个星期前、一周前
        for suffix in ["个星期以前", "个星期前", "个礼拜以前", "个礼拜前", "星期前", "礼拜前", "周以前", "周前"] {
            if let r = find(suffix, in: chars), let run = numeralRun(endingAt: r.lowerBound, in: chars),
               (1...52).contains(run.value) {
                blank(&chars, run.start..<r.upperBound)
                return shifted(-7 * run.value)
            }
        }

        // 上周三、这个星期一、礼拜天
        if let d = extractWeekday(&chars, today: today, calendar: calendar) {
            return d
        }

        // 上个月 28 号
        for prefix in ["上个月", "上月"] {
            if let r = find(prefix, in: chars), let run = numeralRun(startingAt: r.upperBound, in: chars),
               run.end < chars.count, chars[run.end] == "号" || chars[run.end] == "日",
               let lastMonth = calendar.date(byAdding: .month, value: -1, to: today) {
                let c = calendar.dateComponents([.year, .month], from: lastMonth)
                if let y = c.year, let m = c.month, let d = makeDate(y, m, run.value, calendar) {
                    blank(&chars, r.lowerBound..<(run.end + 1))
                    return d
                }
            }
        }

        // 11 月 3 号
        var from = 0
        while let r = find("月", in: chars, from: from) {
            from = r.upperBound
            guard let m = numeralRun(endingAt: r.lowerBound, in: chars), (1...12).contains(m.value),
                  let d = numeralRun(startingAt: r.upperBound, in: chars), d.end < chars.count,
                  chars[d.end] == "号" || chars[d.end] == "日" else { continue }
            let year = calendar.component(.year, from: today)
            if var date = makeDate(year, m.value, d.value, calendar) {
                if date > today, let lastYear = makeDate(year - 1, m.value, d.value, calendar) {
                    date = lastYear
                }
                blank(&chars, m.start..<(d.end + 1))
                return date
            }
        }

        // 25 号（比今天晚就算上个月的）
        var i = 0
        while i < chars.count {
            if chars[i] == "号" || chars[i] == "日",
               let run = numeralRun(endingAt: i, in: chars), (1...31).contains(run.value),
               !(i + 1 < chars.count && chars[i + 1] == "线") {
                let c = calendar.dateComponents([.year, .month], from: today)
                var date: Date? = nil
                if let y = c.year, let m = c.month { date = makeDate(y, m, run.value, calendar) }
                if date == nil || date! > today,
                   let lastMonth = calendar.date(byAdding: .month, value: -1, to: today) {
                    let lc = calendar.dateComponents([.year, .month], from: lastMonth)
                    if let y = lc.year, let m = lc.month { date = makeDate(y, m, run.value, calendar) }
                }
                if let d = date, d <= today {
                    blank(&chars, run.start..<(i + 1))
                    return d
                }
            }
            i += 1
        }
        return nil
    }

    static func extractWeekday(_ chars: inout [Character], today: Date, calendar: Calendar) -> Date? {
        for marker in ["星期", "礼拜", "周"] {
            var from = 0
            while let r = find(marker, in: chars, from: from) {
                from = r.upperBound
                guard r.upperBound < chars.count, let index = weekdayIndex[chars[r.upperBound]] else { continue }
                var start = r.lowerBound
                var weeksBack = 0
                if start >= 2, String(chars[(start - 2)..<start]) == "上个" {
                    weeksBack = 1
                    start -= 2
                } else if start >= 1, chars[start - 1] == "上" {
                    weeksBack = 1
                    start -= 1
                } else if start >= 2, String(chars[(start - 2)..<start]) == "这个" {
                    start -= 2
                } else if start >= 1, chars[start - 1] == "这" || chars[start - 1] == "本" {
                    start -= 1
                }
                let weekday = calendar.component(.weekday, from: today)    // 1 = 星期日
                let sinceMonday = (weekday + 5) % 7
                guard let monday = calendar.date(byAdding: .day, value: -sinceMonday, to: today),
                      var target = calendar.date(byAdding: .day, value: index - 7 * weeksBack, to: monday) else {
                    continue
                }
                if target > today, let earlier = calendar.date(byAdding: .day, value: -7, to: target) {
                    target = earlier
                }
                blank(&chars, start..<(r.upperBound + 1))
                return target
            }
        }
        return nil
    }

    static func makeDate(_ year: Int, _ month: Int, _ day: Int, _ calendar: Calendar) -> Date? {
        guard let date = calendar.date(from: DateComponents(year: year, month: month, day: day)) else { return nil }
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        guard c.year == year, c.month == month, c.day == day else { return nil }
        return calendar.startOfDay(for: date)
    }

    // MARK: - 金额

    static let approximators: Set<Character> = ["多", "来", "余", "几"]
    static let moneyVerbs = [
        "花了", "花", "交了", "交", "缴了", "缴", "付了", "付", "给了", "给", "到了", "到账", "发了", "收到", "收了",
        "领了", "是", "共", "用了", "包了", "随了", "随", "充了", "充", "赚了", "挣了", "退了", "拿了", "掏了", "要",
        "钱", "费", "价", "金",
    ]
    static let measureWords = [
        "个", "斤", "公斤", "千克", "克", "只", "袋", "瓶", "盒", "次", "趟", "件", "双", "张", "本", "位", "岁", "天",
        "号", "月", "年", "点", "楼", "路", "口", "碗", "杯", "份", "粒", "片", "条", "根", "把", "辆", "层", "户", "人",
        "台", "部", "周", "星期", "礼拜", "遍", "回", "顿", "包", "箱", "桶", "支", "枝", "朵", "颗", "头", "套", "节",
        "站", "升", "米", "公里", "里", "吨", "度", "方", "种", "样", "盆", "罐", "听", "板", "排", "串", "分钟", "小时",
        "钟", "届", "期", "级", "轮", "倍", "成", "折",
    ]
    /// 「两块肉」里的「块」是量词，不是钱
    static let blockMeasureNouns = [
        "肉", "豆腐", "蛋糕", "面包", "西瓜", "月饼", "肥皂", "香皂", "糖", "饼", "布", "表", "手表", "姜", "排骨",
        "地", "砖", "石头", "巧克力", "木头", "板", "儿",
    ]
    /// 「一块去」「一块吃」里的「一块」是「一起」
    static let togetherFollowers: Set<Character> = ["去", "走", "吃", "玩", "来", "住", "过", "儿"]

    static func extractAmount(_ chars: [Character]) -> Int? {
        var candidates: [(cents: Int, score: Int)] = []
        var i = 0
        while i < chars.count {
            let c = chars[i]
            let startsNumber = c.asciiDigitValue != nil || ChineseNumber.digitValues[c] != nil || c == "十" || c == "拾"
            guard startsNumber else {
                i += 1
                continue
            }
            var j = i
            var hasYuan = false
            var hasJiao = false
            scan: while j < chars.count {
                let ch = chars[j]
                if ChineseNumber.isNumeralCharacter(ch) || ch == "." {
                    j += 1
                } else if ch == "块" || ch == "元" {
                    if hasYuan || hasJiao { break scan }
                    hasYuan = true
                    j += 1
                } else if ch == "毛" || ch == "角" {
                    if hasJiao { break scan }
                    hasJiao = true
                    j += 1
                } else if ch == "点", !hasYuan, !hasJiao, j + 1 < chars.count, ChineseNumber.digit(chars[j + 1]) != nil {
                    j += 1
                } else if ch == "分", hasYuan || hasJiao {
                    j += 1
                    break scan
                } else if ch == "半", j > i, chars[j - 1] == "块" || chars[j - 1] == "元" || chars[j - 1] == "毛" {
                    j += 1
                    break scan
                } else {
                    break scan
                }
            }
            let token = String(chars[i..<j])
            if let value = moneyValue(token), let cents = Money.cents(fromYuan: value),
               cents > 0, cents <= 10_000_000_000 {
                let s = score(token: token, start: i, end: j, hasUnit: hasYuan || hasJiao, chars: chars)
                candidates.append((cents, s))
            }
            i = max(j, i + 1)
        }
        guard !candidates.isEmpty else { return nil }
        candidates[candidates.count - 1].score += 1          // 钱数一般在句子后面
        var best: (cents: Int, score: Int)? = nil
        for cand in candidates where cand.score >= 0 {
            if best == nil || cand.score >= best!.score { best = cand }
        }
        return best?.cents
    }

    static func score(token: String, start: Int, end: Int, hasUnit: Bool, chars: [Character]) -> Int {
        var score = 0
        var k = end
        while k < chars.count, approximators.contains(chars[k]) { k += 1 }
        let after = String(chars[k..<min(chars.count, k + 3)])
        if hasUnit {
            let blockIsMeasure = token.hasSuffix("块") && blockMeasureNouns.contains(where: { after.hasPrefix($0) })
            let meansTogether = token == "一块" && after.first.map { togetherFollowers.contains($0) } == true
            score += (blockIsMeasure || meansTogether) ? -5 : 3
        } else if let f = after.first, f == "块" || f == "元" || f == "毛" || f == "角" || f == "钱" {
            score += 3
        } else if measureWords.contains(where: { after.hasPrefix($0) }) {
            score -= 5
        }
        let before = String(chars[max(0, start - 3)..<start])
        if moneyVerbs.contains(where: { before.hasSuffix($0) }) { score += 2 }
        if token == "一" || token == "幺" || token == "俩" { score -= 2 }
        return score
    }

    /// 「三十五块五」「三块五毛」「八毛五」「35.5」「三十五点五」「1.5万」「两块半」→ 元
    static func moneyValue(_ token: String) -> Decimal? {
        var s = token
        while s.hasSuffix("零") { s.removeLast() }
        guard !s.isEmpty else { return nil }
        if let idx = s.firstIndex(where: { $0 == "块" || $0 == "元" }) {
            let left = String(s[..<idx])
            var right = String(s[s.index(after: idx)...])
            guard let yuan = decimalNumber(left) else { return nil }
            while right.hasPrefix("零") { right.removeFirst() }
            if right.isEmpty { return yuan }
            if right == "半" { return yuan + Decimal(5) / 10 }
            guard let sub = belowYuan(right) else { return yuan }
            return yuan + sub
        }
        if s.contains("毛") || s.contains("角") { return belowYuan(s) }
        return decimalNumber(s)
    }

    /// 元以下：「五毛五」→0.55、「五角五分」→0.55、「五」→0.5、「50」→0.5、「五分」→0.05
    static func belowYuan(_ text: String) -> Decimal? {
        var s = text
        if let idx = s.firstIndex(where: { $0 == "毛" || $0 == "角" }) {
            guard let jiao = ChineseNumber.value(String(s[..<idx])), jiao < 10 else { return nil }
            var rest = String(s[s.index(after: idx)...])
            var result = jiao / 10
            while rest.hasPrefix("零") { rest.removeFirst() }
            if rest.hasSuffix("分") { rest.removeLast() }
            if rest == "半" { return result + Decimal(5) / 100 }
            if !rest.isEmpty, let fen = ChineseNumber.value(rest), fen < 10 {
                result += fen / 100
            }
            return result
        }
        if s.hasSuffix("分") {
            s.removeLast()
            guard let fen = ChineseNumber.value(s), fen < 100 else { return nil }
            return fen / 100
        }
        guard let n = ChineseNumber.value(s) else { return nil }
        if n < 10 { return n / 10 }
        if n < 100 { return n / 100 }
        return nil
    }

    /// 带「点」的数：「三十五点五」「零点五」「一点五万」
    static func decimalNumber(_ text: String) -> Decimal? {
        guard let p = text.firstIndex(of: "点") else { return ChineseNumber.value(text) }
        let intPart = String(text[..<p])
        var frac = String(text[text.index(after: p)...])
        var multiplier = Decimal(1)
        if let last = frac.last, let u = ChineseNumber.unitValues[last], u >= 100 {
            multiplier = Decimal(u)
            frac.removeLast()
        }
        let whole: Decimal
        if intPart.isEmpty {
            whole = 0
        } else {
            guard let w = ChineseNumber.value(intPart) else { return nil }
            whole = w
        }
        var fraction = Decimal(0)
        var scale = Decimal(1) / 10
        for c in frac {
            guard let d = ChineseNumber.digit(c) else { return nil }
            fraction += Decimal(d) * scale
            scale = scale / 10
        }
        return (whole + fraction) * multiplier
    }

    // MARK: - 小工具

    static func find(_ word: String, in chars: [Character], from start: Int = 0) -> Range<Int>? {
        let w = Array(word)
        guard !w.isEmpty, start >= 0, chars.count >= w.count else { return nil }
        var i = start
        while i + w.count <= chars.count {
            if chars[i] == w[0] && Array(chars[i..<(i + w.count)]) == w { return i..<(i + w.count) }
            i += 1
        }
        return nil
    }

    static func blank(_ chars: inout [Character], _ range: Range<Int>) {
        for k in range where k < chars.count { chars[k] = separator }
    }

    static func isDateNumeral(_ c: Character) -> Bool {
        c.asciiDigitValue != nil || (ChineseNumber.digitValues[c] != nil && c != "俩" && c != "幺") || c == "十"
    }

    /// 紧挨在 end 前面的一串数字
    static func numeralRun(endingAt end: Int, in chars: [Character]) -> (value: Int, start: Int)? {
        guard end <= chars.count else { return nil }
        var s = end
        while s > 0, isDateNumeral(chars[s - 1]) { s -= 1 }
        guard s < end, let v = ChineseNumber.intValue(String(chars[s..<end])) else { return nil }
        return (v, s)
    }

    /// 从 start 开始的一串数字
    static func numeralRun(startingAt start: Int, in chars: [Character]) -> (value: Int, end: Int)? {
        guard start <= chars.count else { return nil }
        var e = start
        while e < chars.count, isDateNumeral(chars[e]) { e += 1 }
        guard e > start, let v = ChineseNumber.intValue(String(chars[start..<e])) else { return nil }
        return (v, e)
    }
}

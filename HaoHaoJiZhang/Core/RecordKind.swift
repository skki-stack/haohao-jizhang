import Foundation

/// 收支类型。界面上一定写明「支出」「收入」，不只靠颜色区分。
enum RecordKind: String, CaseIterable, Codable, Identifiable {
    case expense
    case income

    var id: String { rawValue }

    /// 「支出」或「收入」
    var title: String {
        switch self {
        case .expense: return "支出"
        case .income: return "收入"
        }
    }

    /// 「记一笔支出」「记一笔收入」
    var addTitle: String { "记一笔\(title)" }
}

/// 记账类别。rawValue 会存进手机里，发布以后不要再改。
enum RecordCategory: String, CaseIterable, Codable, Identifiable {
    // 支出
    case groceries
    case meals
    case utilities
    case phone
    case medical
    case transport
    case gifts
    case daily
    case otherExpense
    // 收入
    case pension
    case fromChildren
    case otherIncome

    var id: String { rawValue }

    var kind: RecordKind {
        switch self {
        case .pension, .fromChildren, .otherIncome: return .income
        default: return .expense
        }
    }

    /// 界面上显示的名字（大白话）
    var name: String {
        switch self {
        case .groceries: return "买菜"
        case .meals: return "吃饭"
        case .utilities: return "水电燃气"
        case .phone: return "话费"
        case .medical: return "看病买药"
        case .transport: return "交通"
        case .gifts: return "人情红包"
        case .daily: return "日用品"
        case .otherExpense: return "其他"
        case .pension: return "退休金"
        case .fromChildren: return "子女给的"
        case .otherIncome: return "其他"
        }
    }

    /// SF Symbols 图标名
    var symbol: String {
        switch self {
        case .groceries: return "carrot.fill"
        case .meals: return "fork.knife"
        case .utilities: return "bolt.fill"
        case .phone: return "phone.fill"
        case .medical: return "cross.case.fill"
        case .transport: return "bus.fill"
        case .gifts: return "gift.fill"
        case .daily: return "basket.fill"
        case .otherExpense: return "ellipsis.circle.fill"
        case .pension: return "yensign.circle.fill"
        case .fromChildren: return "heart.fill"
        case .otherIncome: return "ellipsis.circle.fill"
        }
    }

    /// 在 allCases 里的位置，排序时用
    var order: Int { RecordCategory.allCases.firstIndex(of: self) ?? 0 }

    static func all(for kind: RecordKind) -> [RecordCategory] {
        allCases.filter { $0.kind == kind }
    }

    static func other(for kind: RecordKind) -> RecordCategory {
        kind == .expense ? .otherExpense : .otherIncome
    }
}

extension Character {
    /// "0"…"9" 的数值；其他字符（包括中文数字）返回 nil
    var asciiDigitValue: Int? {
        guard unicodeScalars.count == 1, let s = unicodeScalars.first, s.value >= 48, s.value <= 57 else {
            return nil
        }
        return Int(s.value - 48)
    }
}

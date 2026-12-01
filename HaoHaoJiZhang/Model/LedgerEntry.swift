import Foundation
import SwiftData

/// 一笔账。只存在这台手机里（SwiftData），不联网、不上传。
@Model
final class LedgerEntry {
    var uid: UUID = UUID()
    var kindRaw: String = RecordKind.expense.rawValue
    var categoryRaw: String = RecordCategory.otherExpense.rawValue
    var amountCents: Int = 0
    /// 那一天的中午 12 点
    var date: Date = Date()
    var note: String = ""
    var createdAt: Date = Date()

    init(kind: RecordKind, category: RecordCategory, amountCents: Int, date: Date, note: String = "", createdAt: Date = Date()) {
        self.uid = UUID()
        self.kindRaw = kind.rawValue
        self.categoryRaw = category.rawValue
        self.amountCents = amountCents
        self.date = date
        self.note = note
        self.createdAt = createdAt
    }

    convenience init(values: EntryValues) {
        self.init(
            kind: values.kind,
            category: values.category,
            amountCents: values.amountCents,
            date: values.date,
            note: values.note,
            createdAt: values.createdAt
        )
    }

    var kind: RecordKind {
        get { RecordKind(rawValue: kindRaw) ?? .expense }
        set { kindRaw = newValue.rawValue }
    }

    var category: RecordCategory {
        get { RecordCategory(rawValue: categoryRaw) ?? RecordCategory.other(for: kind) }
        set { categoryRaw = newValue.rawValue }
    }

    var snapshot: RecordSnapshot {
        RecordSnapshot(kind: kind, category: category, amountCents: amountCents, date: date)
    }

    func apply(_ values: EntryValues) {
        kindRaw = values.kind.rawValue
        categoryRaw = values.category.rawValue
        amountCents = values.amountCents
        date = values.date
        note = values.note
        createdAt = values.createdAt
    }

    /// 新的在前：先按日子，同一天按记的先后
    static var newestFirst: [SortDescriptor<LedgerEntry>] {
        [SortDescriptor(\LedgerEntry.date, order: .reverse), SortDescriptor(\LedgerEntry.createdAt, order: .reverse)]
    }
}

/// 一笔记录的全部内容（撤销时用来恢复）
struct EntryValues {
    var kind: RecordKind
    var category: RecordCategory
    var amountCents: Int
    var date: Date
    var note: String
    var createdAt: Date

    init(_ entry: LedgerEntry) {
        kind = entry.kind
        category = entry.category
        amountCents = entry.amountCents
        date = entry.date
        note = entry.note
        createdAt = entry.createdAt
    }
}

enum EntryStore {
    @discardableResult
    static func add(
        _ context: ModelContext,
        kind: RecordKind,
        category: RecordCategory,
        amountCents: Int,
        date: Date,
        note: String
    ) -> LedgerEntry {
        let entry = LedgerEntry(
            kind: kind,
            category: category,
            amountCents: amountCents,
            date: DayMath.noon(of: date, calendar: .app),
            note: note.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        context.insert(entry)
        try? context.save()
        return entry
    }

    static func find(_ uid: UUID, in context: ModelContext) -> LedgerEntry? {
        let target = uid
        var descriptor = FetchDescriptor<LedgerEntry>(predicate: #Predicate<LedgerEntry> { $0.uid == target })
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first
    }

    static func all(in context: ModelContext) -> [LedgerEntry] {
        (try? context.fetch(FetchDescriptor<LedgerEntry>(sortBy: LedgerEntry.newestFirst))) ?? []
    }

    /// 记完一笔支出后，如果这个月超了预算，给一句温和的话
    static func budgetNote(in context: ModelContext, budgetCents: Int, now: Date = AppClock.now()) -> String? {
        guard budgetCents > 0 else { return nil }
        let cal = Calendar.app
        let spent = Stats.total(all(in: context).map(\.snapshot), kind: .expense, month: MonthKey(now, calendar: cal), calendar: cal)
        if case .exceeded(let over) = Stats.budget(spent: spent, budget: budgetCents) {
            return "这个月比预算多花了 \(Money.yuan(over))，不要紧，往后留意一下就好。"
        }
        return nil
    }
}

import SwiftData
import SwiftUI

/// 账本：按天分组的明细。日期写成「今天」「昨天」「11月27日 星期四」。
struct LedgerView: View {
    @EnvironmentObject private var app: AppModel
    @Query(sort: LedgerEntry.newestFirst) private var entries: [LedgerEntry]

    var body: some View {
        let cal = Calendar.app
        let now = AppClock.now()
        let groups = Stats.groupByDay(entries, calendar: cal) { $0.date }

        AppScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                PageHeader(title: "账本", speech: { speech(groups, now: now) })
                if groups.isEmpty {
                    EmptyCard(
                        text: "账本里还没有记录。\n回到「记账」页，点「记一笔支出」就能记。",
                        identifier: "ledger.empty"
                    )
                } else {
                    Text("点任意一笔，可以修改或删除。")
                        .textRole(.caption)
                        .foregroundStyle(Theme.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    ForEach(groups, id: \.day) { group in
                        DayHeader(day: group.day, entries: group.items, now: now)
                            .padding(.top, 8)
                        ForEach(group.items) { entry in
                            RecordRow(entry: entry, showDate: false) {
                                app.route = .edit(entry, EditPreset())
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.visible)
    }

    private func speech(_ groups: [DayGroup<LedgerEntry>], now: Date) -> String {
        let cal = Calendar.app
        let days = groups.map { group -> (dayText: String, lines: [String]) in
            let dayText = DayText.relative(group.day, now: now, calendar: cal)
            let lines = group.items.map { "\($0.category.name)，\($0.kind.title)\(SpokenChinese.amount($0.amountCents))" }
            return (dayText, lines)
        }
        return ReadAloud.ledger(days: days)
    }
}

/// 每天的小标题：「今天」  花了 63.5 元
struct DayHeader: View {
    let day: Date
    let entries: [LedgerEntry]
    let now: Date

    var body: some View {
        let cal = Calendar.app
        let spent = entries.filter { $0.kind == .expense }.reduce(0) { $0 + $1.amountCents }
        let earned = entries.filter { $0.kind == .income }.reduce(0) { $0 + $1.amountCents }
        let dayText = DayText.relative(day, now: now, calendar: cal)
        // 一行放得下就写在一行；放不下时日期一行，「支出」「收入」各占一行，不会把数字拆开
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                title(dayText)
                totals(spent: spent, earned: earned)
            }
            VStack(alignment: .leading, spacing: 4) {
                title(dayText)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) { totals(spent: spent, earned: earned) }
                    VStack(alignment: .leading, spacing: 2) { totals(spent: spent, earned: earned) }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func title(_ text: String) -> some View {
        Text(text)
            .textRole(.headline)
            .foregroundStyle(Theme.ink)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private func totals(spent: Int, earned: Int) -> some View {
        if spent > 0 {
            Text("支出 \(Money.yuan(spent))")
                .textRole(.captionBold)
                .foregroundStyle(Theme.expense)
                .fixedSize(horizontal: false, vertical: true)
        }
        if earned > 0 {
            Text("收入 \(Money.yuan(earned))")
                .textRole(.captionBold)
                .foregroundStyle(Theme.income)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

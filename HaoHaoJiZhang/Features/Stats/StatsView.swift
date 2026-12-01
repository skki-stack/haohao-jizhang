import Charts
import SwiftData
import SwiftUI

/// 统计：只做最直白的——这个月花了多少、比上个月多还是少、各类别横向条形图。
struct StatsView: View {
    @Query(sort: LedgerEntry.newestFirst) private var entries: [LedgerEntry]
    @AppStorage(SettingsKeys.budgetCents) private var budgetCents = 0
    @State private var month = MonthKey(AppClock.now(), calendar: .app)

    var body: some View {
        let cal = Calendar.app
        let now = AppClock.now()
        let current = MonthKey(now, calendar: cal)
        let isCurrent = month == current
        let summary = Stats.summary(entries.map(\.snapshot), month: month, calendar: cal)
        let budget = isCurrent ? Stats.budget(spent: summary.expense, budget: budgetCents) : .notSet

        AppScrollView {
            VStack(alignment: .leading, spacing: 18) {
                PageHeader(title: "统计", speech: {
                    ReadAloud.stats(summary, isCurrentMonth: isCurrent, budget: budget)
                })
                MonthSwitcher(month: $month, current: current)
                TotalCard(summary: summary, isCurrent: isCurrent, budget: budget)
                CategoryBars(summary: summary)
                ShareBillButton(content: BillContent.make(entries: entries, month: month, now: now))
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.visible)
    }
}

/// 「‹ 上个月」 2026年11月 「下个月 ›」
struct MonthSwitcher: View {
    @Binding var month: MonthKey
    let current: MonthKey

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(month.title)
                .textRole(.headline)
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("stats.month")
            AdaptiveStack(spacing: 10) {
                Button {
                    month = month.previous
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.left").accessibilityHidden(true)
                        Text("看上个月")
                    }
                    .textRole(.button)
                }
                .buttonStyle(OutlineButtonStyle(minHeight: 60))
                .accessibilityIdentifier("stats.previous")
                if month < current {
                    Button {
                        month = month.next == current ? current : month.next
                    } label: {
                        HStack(spacing: 6) {
                            Text(verbatim: month.next == current ? "回到这个月" : "看下个月")
                            Image(systemName: "chevron.right").accessibilityHidden(true)
                        }
                        .textRole(.button)
                    }
                    .buttonStyle(OutlineButtonStyle(minHeight: 60))
                    .accessibilityIdentifier("stats.next")
                }
            }
        }
    }
}

/// 一共花了多少、和上个月比
struct TotalCard: View {
    let summary: MonthSummary
    let isCurrent: Bool
    let budget: BudgetStatus

    private var title: String {
        isCurrent ? "这个月一共花了" : "\(summary.month.monthName)一共花了"
    }

    var body: some View {
        Card {
            Text(title)
                .textRole(.headline)
                .foregroundStyle(Theme.ink)
            AmountText(kind: nil, cents: summary.expense, role: .amount, color: Theme.expense)
                .accessibilityIdentifier("stats.total")
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: comparisonSymbol)
                    .textRole(.headline)
                    .foregroundStyle(Theme.ink)
                    .accessibilityHidden(true)
                Text(summary.comparison.sentence)
                    .textRole(.bodyBold)
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("stats.comparison")
            }
            if summary.income > 0 {
                Text("收入一共 \(Money.yuan(summary.income))")
                    .textRole(.bodyBold)
                    .foregroundStyle(Theme.income)
                    .fixedSize(horizontal: false, vertical: true)
            }
            BudgetNote(status: budget)
        }
    }

    private var comparisonSymbol: String {
        switch summary.comparison {
        case .more: return "arrow.up.circle.fill"
        case .less: return "arrow.down.circle.fill"
        case .same: return "equal.circle.fill"
        case .noPrevious: return "info.circle.fill"
        }
    }
}

/// 各类别横向条形图（Swift Charts）。类别名和金额直接写在条上方，没有饼图、没有小字图例。
struct CategoryBars: View {
    let summary: MonthSummary

    var body: some View {
        let items = summary.expenseBreakdown
        let maxYuan = Double(items.first?.cents ?? 0) / 100
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle("钱花在哪儿了")
            if items.isEmpty {
                EmptyCard(text: "这个月还没有记支出。", identifier: "stats.empty")
            } else {
                ForEach(items) { item in
                    VStack(alignment: .leading, spacing: 6) {
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 10) {
                                CategoryIcon(category: item.category, size: 40)
                                Text(item.category.name).textRole(.headline)
                                Spacer(minLength: 8)
                                Text(Money.yuan(item.cents)).textRole(.headline)
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 10) {
                                    CategoryIcon(category: item.category, size: 40)
                                    Text(item.category.name).textRole(.headline)
                                }
                                Text(Money.yuan(item.cents)).textRole(.headline)
                            }
                        }
                        .foregroundStyle(Theme.ink)

                        Chart {
                            BarMark(
                                x: .value("金额", Double(item.cents) / 100),
                                y: .value("类别", item.category.name)
                            )
                            .foregroundStyle(Theme.expense)
                            .cornerRadius(6)
                        }
                        .chartXScale(domain: 0...max(maxYuan, 0.01))
                        .chartXAxis(.hidden)
                        .chartYAxis(.hidden)
                        .chartLegend(.hidden)
                        .frame(height: 30)
                        .accessibilityHidden(true)
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(Theme.border.opacity(0.5), lineWidth: 1.5)
                    )
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(item.category.name)，\(Money.yuan(item.cents))，记了\(item.count)笔")
                    .accessibilityIdentifier("stats.bar.\(item.category.rawValue)")
                }
            }
        }
    }
}

/// 发给子女：一键把账单做成图片，用系统分享发到微信
struct ShareBillButton: View {
    let content: BillContent

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("发给子女")
            Button {
                if let image = BillSharing.render(content) {
                    BillSharing.share(image)
                }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "square.and.arrow.up").accessibilityHidden(true)
                    Text("把这个月的账单发给子女")
                }
                .textRole(.bigButton)
            }
            .buttonStyle(FilledButtonStyle(color: Theme.income, minHeight: 76))
            .accessibilityIdentifier("stats.share")
            Text("会做成一张图片，再选「微信」发给家里人就行。")
                .textRole(.caption)
                .foregroundStyle(Theme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

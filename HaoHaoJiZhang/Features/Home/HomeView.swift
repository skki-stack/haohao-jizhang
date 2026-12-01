import SwiftData
import SwiftUI

/// 首页（「记账」标签）：今天花了多少、这个月花了多少、三个大按钮、最近 5 笔
struct HomeView: View {
    @EnvironmentObject private var app: AppModel
    @Query(sort: LedgerEntry.newestFirst) private var entries: [LedgerEntry]
    @AppStorage(SettingsKeys.budgetCents) private var budgetCents = 0

    var body: some View {
        let cal = Calendar.app
        let now = AppClock.now()
        let snapshots = entries.map(\.snapshot)
        let todaySpent = Stats.total(snapshots, kind: .expense, sameDayAs: now, calendar: cal)
        let monthSpent = Stats.total(snapshots, kind: .expense, month: MonthKey(now, calendar: cal), calendar: cal)
        let budget = Stats.budget(spent: monthSpent, budget: budgetCents)
        let recent = Array(entries.prefix(5))

        AppScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HomeHeader(
                    speech: {
                        let latest = recent.first.map { e in
                            ReadAloud.record(
                                kind: e.kind,
                                category: e.category,
                                cents: e.amountCents,
                                dayText: DayText.relative(e.date, now: now, calendar: cal)
                            )
                        }
                        return ReadAloud.home(todayExpense: todaySpent, monthExpense: monthSpent, budget: budget, latest: latest)
                    },
                    onSettings: { app.route = .settings }
                )

                SummaryCard(todaySpent: todaySpent, monthSpent: monthSpent, budget: budget)

                VStack(spacing: 14) {
                    BigActionButton(title: "记一笔支出", symbol: "cart.fill", color: Theme.expense, identifier: "home.addExpense") {
                        app.route = .add(.expense, AddPreset())
                    }
                    BigActionButton(title: "记一笔收入", symbol: "yensign.circle.fill", color: Theme.income, identifier: "home.addIncome") {
                        app.route = .add(.income, AddPreset())
                    }
                    BigActionButton(title: "说话记账", symbol: "mic.fill", color: Theme.primary, identifier: "home.voice") {
                        app.route = .voice(VoicePreset())
                    }
                }

                RecentSection(
                    entries: recent,
                    onTap: { app.route = .edit($0, EditPreset()) },
                    onShowAll: { app.tab = .ledger }
                )
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.visible)
    }
}

/// 首页顶部：左边「读给我听」，右上角「设置」（都带文字）。
/// 字特别大、一行放不下时，「设置」仍然在最上面靠右，「读给我听」挪到下一行。
struct HomeHeader: View {
    let speech: () -> String
    let onSettings: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                ReadAloudButton(speech: speech)
                Spacer(minLength: 8)
                settingsButton
            }
            VStack(alignment: .trailing, spacing: 10) {
                settingsButton
                HStack(spacing: 0) {
                    ReadAloudButton(speech: speech)
                    Spacer(minLength: 0)
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .padding(.top, 8)
    }

    private var settingsButton: some View {
        Button(action: onSettings) {
            HStack(spacing: 6) {
                Image(systemName: "gearshape.fill").accessibilityHidden(true)
                Text("设置")
            }
            .textRole(.button)
        }
        .buttonStyle(PillButtonStyle())
        .accessibilityLabel("设置")
        .accessibilityIdentifier("home.settings")
        .accessibilityShowsLargeContentViewer()
    }
}

/// 「今天花了 xx 元」「这个月花了 xx 元」
struct SummaryCard: View {
    let todaySpent: Int
    let monthSpent: Int
    let budget: BudgetStatus

    var body: some View {
        Card {
            line(title: "今天花了", cents: todaySpent, identifier: "home.today")
            Rectangle().fill(Theme.border.opacity(0.35)).frame(height: 1.5)
            line(title: "这个月花了", cents: monthSpent, identifier: "home.month")
            BudgetNote(status: budget)
        }
    }

    private func line(title: String, cents: Int, identifier: String) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(title).textRole(.headline).foregroundStyle(Theme.ink)
                Spacer(minLength: 8)
                AmountText(kind: nil, cents: cents, role: .amount)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).textRole(.headline).foregroundStyle(Theme.ink)
                AmountText(kind: nil, cents: cents, role: .amount)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title) \(Money.yuan(cents))")
        .accessibilityIdentifier(identifier)
    }
}

/// 预算提醒：语气温和，不用红色、不用感叹号
struct BudgetNote: View {
    let status: BudgetStatus

    var body: some View {
        switch status {
        case .notSet:
            EmptyView()
        case .within(let remaining):
            NoticeCard(
                symbol: "checkmark.seal.fill",
                text: remaining == 0 ? "这个月的预算刚好用完。" : "这个月预算还能花 \(Money.yuan(remaining))。",
                background: Theme.incomeTint
            )
        case .exceeded(let over):
            NoticeCard(
                symbol: "lightbulb.fill",
                text: "这个月比预算多花了 \(Money.yuan(over))。不要紧，往后留意一下就好。"
            )
        }
    }
}

/// 首页三个超大按钮
struct BigActionButton: View {
    let title: String
    let symbol: String
    let color: Color
    let identifier: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 14) {
                    Image(systemName: symbol).accessibilityHidden(true)
                    Text(title)
                }
                VStack(spacing: 6) {
                    Image(systemName: symbol).accessibilityHidden(true)
                    Text(title)
                }
            }
            .textRole(.bigButton)
        }
        .buttonStyle(FilledButtonStyle(color: color, minHeight: 84))
        .accessibilityLabel(title)
        .accessibilityIdentifier(identifier)
    }
}

/// 最近记的几笔
struct RecentSection: View {
    let entries: [LedgerEntry]
    let onTap: (LedgerEntry) -> Void
    let onShowAll: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle("最近记的")
            if entries.isEmpty {
                EmptyCard(text: "还没有记账。\n点上面的「记一笔支出」，试着记一笔吧。", identifier: "home.empty")
            } else {
                ForEach(entries) { entry in
                    RecordRow(entry: entry) { onTap(entry) }
                }
                Button(action: onShowAll) {
                    HStack(spacing: 8) {
                        Text("看全部账本")
                        Image(systemName: "chevron.right").accessibilityHidden(true)
                    }
                    .textRole(.button)
                }
                .buttonStyle(OutlineButtonStyle())
                .accessibilityIdentifier("home.showAll")
            }
        }
    }
}

/// 一笔记录（首页和账本共用）。整行都能点，点了可以修改或删除。
struct RecordRow: View {
    let entry: LedgerEntry
    var showDate: Bool = true
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicType

    var body: some View {
        let dayText = DayText.relative(entry.date, now: AppClock.now(), calendar: .app)
        let iconSize = Metrics.scaled(46, dynamicType)
        Button(action: action) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    CategoryIcon(category: entry.category, size: iconSize)
                    info(dayText)
                    Spacer(minLength: 8)
                    AmountText(kind: entry.kind, cents: entry.amountCents)
                    Image(systemName: "chevron.right")
                        .textRole(.bodyBold)
                        .foregroundStyle(Theme.inkSecondary)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .top, spacing: 12) {
                        CategoryIcon(category: entry.category, size: iconSize)
                        info(dayText)
                    }
                    AmountText(kind: entry.kind, cents: entry.amountCents)
                    Text("点这里修改 ›")
                        .textRole(.caption)
                        .foregroundStyle(Theme.inkSecondary)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 76, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.card))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Theme.border.opacity(0.6), lineWidth: 1.5)
            )
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(PressFeedbackStyle())
        .accessibilityLabel(accessibilityText(dayText))
        .accessibilityHint("点一下可以修改或删除")
        .accessibilityIdentifier("record.row")
    }

    private func info(_ dayText: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(entry.category.name)
                .textRole(.headline)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            if showDate {
                Text(dayText)
                    .textRole(.caption)
                    .foregroundStyle(Theme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !entry.note.isEmpty {
                Text(entry.note)
                    .textRole(.caption)
                    .foregroundStyle(Theme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func accessibilityText(_ dayText: String) -> String {
        var s = "\(dayText)，\(entry.category.name)，\(entry.kind.title) \(Money.yuan(entry.amountCents))"
        if !entry.note.isEmpty { s += "，备注：\(entry.note)" }
        return s
    }
}

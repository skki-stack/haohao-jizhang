import SwiftUI
import UserNotifications

/// 设置：字的大小、每天提醒、每月预算。全用大白话。
struct SettingsView: View {
    @EnvironmentObject private var app: AppModel
    @AppStorage(SettingsKeys.fontLevel) private var fontLevelRaw = 0
    @AppStorage(SettingsKeys.reminderEnabled) private var reminderEnabled = true
    @AppStorage(SettingsKeys.reminderHour) private var reminderHour = 20
    @AppStorage(SettingsKeys.reminderMinute) private var reminderMinute = 0
    @AppStorage(SettingsKeys.budgetCents) private var budgetCents = 0
    @State private var notificationStatus: UNAuthorizationStatus = .notDetermined
    @State private var editingBudget = false
    @State private var budgetInput = AmountInput()

    private var level: FontLevel { FontLevel(rawValue: fontLevelRaw) ?? .large }
    private var clockText: String { DayText.clock(hour: reminderHour, minute: reminderMinute) }

    var body: some View {
        VStack(spacing: 0) {
            SubPageHeader(title: "设置", onBack: { app.route = nil }, speech: speechText)
            AppScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    fontCard
                    reminderCard
                    budgetCard
                    helpCard
                    aboutCard
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.visible)
        }
        .background(Theme.page.ignoresSafeArea())
        .task {
            if !LaunchOptions.current.disableSystemPrompts {
                notificationStatus = await ReminderScheduler.authorizationStatus()
            }
        }
    }

    // MARK: 字的大小

    private var fontCard: some View {
        Card {
            SectionTitle("字的大小")
            Text("现在是：\(level.title)").textRole(.body).foregroundStyle(Theme.ink)
            AdaptiveStack(spacing: 10) {
                ForEach(FontLevel.allCases) { option in
                    choiceButton(option.title, selected: option == level, identifier: "font.\(option.rawValue)") {
                        fontLevelRaw = option.rawValue
                    }
                }
            }
            Text("改了以后，整个 App 的字都会马上跟着变。")
                .textRole(.caption)
                .foregroundStyle(Theme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: 每天提醒

    private var reminderCard: some View {
        Card {
            SectionTitle("每天提醒我记账")
            AdaptiveStack(spacing: 10) {
                choiceButton("提醒我", selected: reminderEnabled, identifier: "reminder.on") {
                    setReminder(true)
                }
                choiceButton("不用提醒", selected: !reminderEnabled, identifier: "reminder.off") {
                    setReminder(false)
                }
            }
            if reminderEnabled {
                Text("每天\(clockText)提醒您")
                    .textRole(.headline)
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("reminder.time")
                AdaptiveStack(spacing: 10) {
                    Button {
                        shiftReminder(by: -30)
                    } label: {
                        Text("早半小时").textRole(.button)
                    }
                    .buttonStyle(OutlineButtonStyle(minHeight: 60))
                    Button {
                        shiftReminder(by: 30)
                    } label: {
                        Text("晚半小时").textRole(.button)
                    }
                    .buttonStyle(OutlineButtonStyle(minHeight: 60))
                }
                if notificationStatus == .denied {
                    NoticeCard(text: "手机没有允许「好好记账」发提醒。想收到提醒，请打开手机的「设置」→「通知」→「好好记账」，把「允许通知」打开。")
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    } label: {
                        Text("去手机设置里打开").textRole(.button)
                    }
                    .buttonStyle(OutlineButtonStyle())
                }
            }
        }
    }

    // MARK: 每月预算

    private var budgetCard: some View {
        Card {
            SectionTitle("每月预算")
            Text(verbatim: budgetCents > 0 ? "每月预算：\(Money.yuan(budgetCents))" : "还没有设预算")
                .textRole(.headline)
                .foregroundStyle(Theme.ink)
                .accessibilityIdentifier("budget.value")
            Text("花超了只会温和地提醒一下，不会影响记账。")
                .textRole(.caption)
                .foregroundStyle(Theme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if editingBudget {
                AmountDisplay(input: budgetInput) {
                    budgetInput.clear()
                }
                AmountKeypad(input: $budgetInput)
                AdaptiveStack(spacing: 10) {
                    Button {
                        budgetCents = budgetInput.cents
                        editingBudget = false
                        Haptics.success()
                    } label: {
                        Text("设好了").textRole(.button)
                    }
                    .buttonStyle(FilledButtonStyle(minHeight: 60))
                    .accessibilityIdentifier("budget.done")
                    Button {
                        budgetCents = 0
                        editingBudget = false
                    } label: {
                        Text("不设预算").textRole(.button)
                    }
                    .buttonStyle(OutlineButtonStyle(minHeight: 60))
                }
            } else {
                Button {
                    budgetInput = AmountInput(cents: budgetCents)
                    editingBudget = true
                } label: {
                    Text(verbatim: budgetCents > 0 ? "改预算" : "设一个预算").textRole(.button)
                }
                .buttonStyle(OutlineButtonStyle())
                .accessibilityIdentifier("budget.edit")
            }
        }
    }

    // MARK: 说明

    private var helpCard: some View {
        Card {
            SectionTitle("怎么用")
            Button {
                app.route = .onboarding(page: 0)
            } label: {
                Text("再看一遍怎么记账").textRole(.button)
            }
            .buttonStyle(OutlineButtonStyle())
            .accessibilityIdentifier("settings.help")
        }
    }

    private var aboutCard: some View {
        Card {
            SectionTitle("关于好好记账")
            Text("账只存在这台手机上：不用注册，不用登录，不会把账传到网上，也没有广告。")
                .textRole(.body)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text("注意：删掉这个 App，记的账也会一起删掉。")
                .textRole(.body)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text("版本 1.0")
                .textRole(.caption)
                .foregroundStyle(Theme.inkSecondary)
        }
    }

    // MARK: 小部件和动作

    private func choiceButton(_ title: String, selected: Bool, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if selected {
                    Image(systemName: "checkmark").accessibilityHidden(true)
                }
                Text(title)
            }
            .textRole(.button)
            .frame(maxWidth: .infinity, minHeight: 64)
            .padding(.horizontal, 8)
        }
        .buttonStyle(TileButtonStyle(isSelected: selected))
        .accessibilityLabel(selected ? "\(title)，已选" : title)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
        .accessibilityIdentifier(identifier)
    }

    private func setReminder(_ on: Bool) {
        reminderEnabled = on
        guard !LaunchOptions.current.disableSystemPrompts else { return }
        if on {
            Task {
                await ReminderScheduler.enable(hour: reminderHour, minute: reminderMinute)
                notificationStatus = await ReminderScheduler.authorizationStatus()
            }
        } else {
            ReminderScheduler.disable()
        }
    }

    private func shiftReminder(by minutes: Int) {
        let total = ((reminderHour * 60 + reminderMinute + minutes) % (24 * 60) + 24 * 60) % (24 * 60)
        reminderHour = total / 60
        reminderMinute = total % 60
        guard reminderEnabled, !LaunchOptions.current.disableSystemPrompts else { return }
        Task {
            await ReminderScheduler.enable(hour: reminderHour, minute: reminderMinute)
        }
    }

    private func speechText() -> String {
        var s = "这里是设置。现在字的大小是\(level.title)。"
        s += reminderEnabled ? "每天\(clockText)提醒您记账。" : "现在不提醒记账。"
        s += budgetCents > 0 ? "每月预算是\(SpokenChinese.amount(budgetCents))。" : "还没有设每月预算。"
        return s
    }
}

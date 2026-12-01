import SwiftUI

/// 第一次打开时的 3 页说明：大图大字，可以跳过
struct OnboardingView: View {
    @EnvironmentObject private var app: AppModel
    @AppStorage(SettingsKeys.hasOnboarded) private var hasOnboarded = false
    @AppStorage(SettingsKeys.reminderEnabled) private var reminderEnabled = true
    @AppStorage(SettingsKeys.reminderHour) private var reminderHour = 20
    @AppStorage(SettingsKeys.reminderMinute) private var reminderMinute = 0
    @State private var page: Int

    private let titles = [
        "花了钱，就点「记一笔支出」",
        "先选是什么钱，再输多少钱",
        "不想按键？说一句话就行",
    ]
    private let texts = [
        "首页有三个大按钮。花了钱点「记一笔支出」，收到钱点「记一笔收入」。",
        "第 1 步：点是什么钱，比如「买菜」。\n第 2 步：按数字输入多少钱，再点「记下来」。\n记错了不要怕，10 秒内可以点「撤销」。",
        "点「说话记账」，对着手机说「买菜花了三十五块五」，就记好了。\n每一页都有「读给我听」，可以把内容念给您听。",
    ]

    init(startPage: Int = 0) {
        _page = State(initialValue: min(max(startPage, 0), 2))
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            AppScrollView {
                VStack(spacing: 22) {
                    Text("第 \(page + 1) 页，共 3 页")
                        .textRole(.bodyBold)
                        .foregroundStyle(Theme.inkSecondary)
                        .accessibilityIdentifier("onboarding.page")
                    illustration
                        .accessibilityHidden(true)
                    Text(titles[page])
                        .textRole(.title)
                        .foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Text(texts[page])
                        .textRole(.body)
                        .foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    ReadAloudButton(speech: { "\(titles[page])。\(texts[page])" })
                        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            bottomButton
        }
        .background(Theme.page.ignoresSafeArea())
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            if page > 0 {
                Button {
                    withAnimation { page -= 1 }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.left").accessibilityHidden(true)
                        Text("上一页")
                    }
                    .textRole(.button)
                }
                .buttonStyle(PillButtonStyle())
                .accessibilityIdentifier("onboarding.prev")
            }
            Spacer(minLength: 8)
            Button(action: finish) {
                Text("跳过").textRole(.button)
            }
            .buttonStyle(PillButtonStyle())
            .accessibilityLabel("跳过说明")
            .accessibilityIdentifier("onboarding.skip")
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    private var bottomButton: some View {
        Group {
            if page < 2 {
                Button {
                    withAnimation { page += 1 }
                } label: {
                    HStack(spacing: 10) {
                        Text("下一页")
                        Image(systemName: "arrow.right").accessibilityHidden(true)
                    }
                    .textRole(.bigButton)
                }
                .buttonStyle(FilledButtonStyle(minHeight: 72))
                .accessibilityLabel("下一页")
                .accessibilityIdentifier("onboarding.next")
            } else {
                Button(action: finish) {
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.circle.fill").accessibilityHidden(true)
                        Text("开始记账")
                    }
                    .textRole(.bigButton)
                }
                .buttonStyle(FilledButtonStyle(color: Theme.income, minHeight: 72))
                .accessibilityLabel("开始记账")
                .accessibilityIdentifier("onboarding.start")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    // MARK: 大图（用图形拼出来的示意图）

    @ViewBuilder private var illustration: some View {
        switch page {
        case 0:
            VStack(spacing: 10) {
                miniButton("记一笔支出", symbol: "cart.fill", color: Theme.expense, highlighted: true)
                miniButton("记一笔收入", symbol: "yensign.circle.fill", color: Theme.income, highlighted: false)
                miniButton("说话记账", symbol: "mic.fill", color: Theme.primary, highlighted: false)
            }
            .padding(18)
            .background(phoneFrame)
            .overlay(alignment: .topTrailing) {
                Image(systemName: "hand.point.up.left.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(Theme.ink)
                    .offset(x: 6, y: 50)
            }
        case 1:
            VStack(spacing: 14) {
                HStack(spacing: 10) {
                    miniTile(.groceries, selected: true)
                    miniTile(.meals, selected: false)
                    miniTile(.medical, selected: false)
                }
                Image(systemName: "arrow.down")
                    .font(.system(size: 36, weight: .bold))
                    .foregroundStyle(Theme.primary)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("35").font(.system(size: 56, weight: .heavy, design: .rounded))
                    Text("元").font(.system(size: 28, weight: .bold))
                }
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 14).fill(Color.white))
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.ink, lineWidth: 2))
                Text("记下来")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(Color.white)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Theme.primary))
            }
            .padding(18)
            .background(phoneFrame)
        default:
            VStack(spacing: 16) {
                Image(systemName: "mic.fill")
                    .font(.system(size: 64, weight: .bold))
                    .foregroundStyle(Color.white)
                    .frame(width: 130, height: 130)
                    .background(Circle().fill(Theme.primary))
                Text("「买菜花了三十五块五」")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 18).fill(Theme.primaryTint))
                HStack(spacing: 8) {
                    Image(systemName: "speaker.wave.2.fill")
                    Text("读给我听")
                }
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(Theme.primary)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .overlay(Capsule().strokeBorder(Theme.primary, lineWidth: 2))
            }
            .padding(18)
            .frame(maxWidth: .infinity)
            .background(phoneFrame)
        }
    }

    private var phoneFrame: some View {
        RoundedRectangle(cornerRadius: 28, style: .continuous)
            .fill(Theme.card)
            .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Theme.border, lineWidth: 3))
    }

    private func miniButton(_ title: String, symbol: String, color: Color, highlighted: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
            Text(title)
        }
        .font(.system(size: 24, weight: .bold))
        .foregroundStyle(Color.white)
        .frame(maxWidth: .infinity, minHeight: 58)
        .background(RoundedRectangle(cornerRadius: 14).fill(color))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.ink, lineWidth: highlighted ? 5 : 0))
    }

    private func miniTile(_ category: RecordCategory, selected: Bool) -> some View {
        VStack(spacing: 6) {
            CategoryIcon(category: category, size: 44)
            Text(category.name)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, minHeight: 96)
        .background(RoundedRectangle(cornerRadius: 14).fill(selected ? Theme.primaryTint : Color.white))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(selected ? Theme.primary : Theme.border, lineWidth: selected ? 4 : 2))
    }

    // MARK: 结束

    private func finish() {
        hasOnboarded = true
        app.route = nil
        guard !LaunchOptions.current.disableSystemPrompts, reminderEnabled else { return }
        let hour = reminderHour
        let minute = reminderMinute
        Task {
            try? await Task.sleep(nanoseconds: 600_000_000)
            await ReminderScheduler.enable(hour: hour, minute: minute)
        }
    }
}

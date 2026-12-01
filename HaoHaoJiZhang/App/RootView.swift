import SwiftData
import SwiftUI

struct RootView: View {
    @EnvironmentObject private var app: AppModel
    @EnvironmentObject private var speaker: Speaker
    @Environment(\.modelContext) private var context
    @AppStorage(SettingsKeys.hasOnboarded) private var hasOnboarded = false
    @State private var didLaunch = false

    var body: some View {
        ZStack {
            Theme.page.ignoresSafeArea()
            currentPage
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            // 页面往上滑时，内容不会跑到顶部的时间、电量下面，和它们叠在一起
            Color.clear
                .frame(height: 0)
                .background(Theme.page)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                if let toast = app.toast {
                    ToastView(
                        toast: toast,
                        onUndo: { app.undo(in: context) },
                        onClose: { app.closeToast() }
                    )
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                AppTabBar(selection: $app.tab)
            }
        }
        .fullScreenCover(item: $app.route) { route in
            RouteView(route: route)
                .environmentObject(app)
                .environmentObject(speaker)
                .modifier(AppAppearance())
        }
        .onChange(of: app.tab) { _, _ in
            speaker.stop()
        }
        .onChange(of: app.route?.id) { _, _ in
            speaker.stop()
        }
        .onAppear(perform: onLaunch)
    }

    @ViewBuilder private var currentPage: some View {
        switch app.tab {
        case .home: HomeView()
        case .ledger: LedgerView()
        case .stats: StatsView()
        }
    }

    private func onLaunch() {
        guard !didLaunch else { return }
        didLaunch = true
        let options = LaunchOptions.current
        if options.showOnboarding || (!hasOnboarded && !options.skipOnboarding) {
            app.route = .onboarding(page: 0)
            return
        }
        #if DEBUG
        if let screen = options.screen {
            ScreenshotRouter.open(screen, app: app, context: context)
        }
        #endif
        if !options.disableSystemPrompts {
            Task { await ReminderScheduler.refreshIfAllowed() }
        }
    }
}

/// 第二层页面
struct RouteView: View {
    let route: Route

    var body: some View {
        switch route {
        case .add(let kind, let preset):
            AddRecordView(kind: kind, preset: preset)
        case .voice(let preset):
            VoiceEntryView(preset: preset)
        case .edit(let entry, let preset):
            EditRecordView(entry: entry, preset: preset)
        case .settings:
            SettingsView()
        case .onboarding(let page):
            OnboardingView(startPage: page)
        case .billPreview:
            BillPreviewView()
        }
    }
}

/// 底部三个带文字的大标签。选中的是实心深蓝底，不只靠颜色区分。
struct AppTabBar: View {
    @Binding var selection: AppTab

    var body: some View {
        HStack(spacing: 8) {
            ForEach(AppTab.allCases) { tab in
                let selected = tab == selection
                Button {
                    selection = tab
                } label: {
                    VStack(spacing: 2) {
                        Image(systemName: tab.symbol)
                            .font(.system(size: 24, weight: .bold))
                            .accessibilityHidden(true)
                        Text(tab.title)
                            .textRole(.tab)
                    }
                    .foregroundStyle(selected ? Color.white : Theme.ink)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity, minHeight: 68)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(selected ? Theme.primary : Color.white)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(selected ? Theme.primary : Theme.border, lineWidth: 2)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(PressFeedbackStyle())
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(selected ? [.isSelected] : [])
                .accessibilityIdentifier("tab.\(tab.rawValue)")
                .accessibilityShowsLargeContentViewer()
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, 8)
        .padding(.bottom, 6)
        .background(Theme.card.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) {
            Rectangle().fill(Theme.border).frame(height: 1.5)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

/// 记完一笔后的大字提示：「已记下：买菜 35 元」，10 秒内可以撤销
struct ToastView: View {
    let toast: ToastState
    let onUndo: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: toast.undo == nil ? "info.circle.fill" : "checkmark.circle.fill")
                    .textRole(.headline)
                    .accessibilityHidden(true)
                Text(toast.message)
                    .textRole(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("toast.message")
            }
            if let detail = toast.detail {
                Text(detail)
                    .textRole(.body)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if toast.undo == nil {
                okButton
            } else {
                // 「撤销（N 秒）」占大半行、一行写完；「好的」只要够用的宽度。字特别大时上下排。
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        undoButton
                        okButton.fixedSize(horizontal: true, vertical: false)
                    }
                    VStack(spacing: 10) {
                        undoButton
                        okButton
                    }
                }
            }
        }
        .foregroundStyle(Color.white)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.toast))
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }

    @ViewBuilder private var undoButton: some View {
        if toast.undo != nil {
            Button(action: onUndo) {
                TimelineView(.periodic(from: Date(), by: 1)) { context in
                    let left = max(0, Int(ceil(toast.expires.timeIntervalSince(context.date))))
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.uturn.backward").accessibilityHidden(true)
                        Text("撤销（\(left) 秒）")
                    }
                    .textRole(.button)
                }
            }
            .buttonStyle(FilledButtonStyle(color: .white, textColor: Theme.ink, minHeight: 60))
            .accessibilityLabel("撤销")
            .accessibilityIdentifier("toast.undo")
        }
    }

    private var okButton: some View {
        Button(action: onClose) {
            Text("好的").textRole(.button)
        }
        .buttonStyle(OutlineButtonStyle(color: .white, minHeight: 60, fill: Theme.toast, pressedFill: Theme.inkSecondary))
        .accessibilityIdentifier("toast.ok")
    }
}

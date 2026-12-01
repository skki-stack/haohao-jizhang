#if DEBUG
import SwiftData
import SwiftUI

/// 自动截图用：启动参数 -screen <名字> 直接打开某个页面
@MainActor
enum ScreenshotRouter {
    static let screens = [
        "onboarding1", "onboarding2", "onboarding3", "home", "addExpense", "addIncome", "amount", "bigAmount",
        "otherDay", "saved", "voice", "voiceListening", "voiceConfirm", "ledger", "edit", "deleteConfirm",
        "stats", "settings", "bill",
    ]

    static func open(_ screen: String, app: AppModel, context: ModelContext) {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 300_000_000)
            let first = EntryStore.all(in: context).first
            switch screen {
            case "onboarding1": app.route = .onboarding(page: 0)
            case "onboarding2": app.route = .onboarding(page: 1)
            case "onboarding3": app.route = .onboarding(page: 2)
            case "addExpense": app.route = .add(.expense, AddPreset())
            case "addIncome": app.route = .add(.income, AddPreset())
            case "amount":
                app.route = .add(.expense, AddPreset(step: 2, category: .groceries, amountCents: 3_550))
            case "bigAmount":
                app.route = .add(.expense, AddPreset(step: 2, category: .groceries, amountCents: 1_000_000, showBigConfirm: true))
            case "otherDay":
                app.route = .add(.expense, AddPreset(step: 2, category: .groceries, amountCents: 3_550, showOtherDays: true))
            case "saved":
                let entry = EntryStore.add(context, kind: .expense, category: .groceries, amountCents: 3_500, date: AppClock.now(), note: "")
                // 截图时和真用时一样是 10 秒；按钮尺寸检查要慢慢数按钮，用 -holdToast 让提示多留一会儿
                app.showToast("已记下：买菜 35 元", undo: .removeInserted(entry.uid), seconds: LaunchOptions.current.holdToast ? 120 : 10)
            case "voice": app.route = .voice(VoicePreset())
            case "voiceListening": app.route = .voice(VoicePreset(listeningPartial: "买菜花了三十五"))
            case "voiceConfirm": app.route = .voice(VoicePreset(confirmText: "买菜花了三十五块五"))
            case "ledger": app.tab = .ledger
            case "edit":
                app.tab = .ledger
                if let first { app.route = .edit(first, EditPreset()) }
            case "deleteConfirm":
                app.tab = .ledger
                if let first { app.route = .edit(first, EditPreset(showDeleteConfirm: true)) }
            case "stats": app.tab = .stats
            case "settings": app.route = .settings
            case "bill":
                app.tab = .stats
                app.route = .billPreview
            default: break
            }
        }
    }
}
#endif

import SwiftData
import SwiftUI

enum SettingsKeys {
    static let fontLevel = "fontLevel"
    static let hasOnboarded = "hasOnboarded"
    static let reminderEnabled = "reminderEnabled"
    static let reminderHour = "reminderHour"
    static let reminderMinute = "reminderMinute"
    static let budgetCents = "budgetCents"

    static func resetAll() {
        let defaults = UserDefaults.standard
        for key in [fontLevel, hasOnboarded, reminderEnabled, reminderHour, reminderMinute, budgetCents] {
            defaults.removeObject(forKey: key)
        }
    }
}

/// 底部只有三个标签
enum AppTab: String, CaseIterable, Identifiable {
    case home
    case ledger
    case stats

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "记账"
        case .ledger: return "账本"
        case .stats: return "统计"
        }
    }

    var symbol: String {
        switch self {
        case .home: return "square.and.pencil"
        case .ledger: return "book.closed.fill"
        case .stats: return "chart.bar.fill"
        }
    }
}

struct AddPreset {
    var step = 1
    var category: RecordCategory? = nil
    var amountCents = 0
    var dayOffset = 0
    var showBigConfirm = false
    var showOtherDays = false
}

struct VoicePreset {
    var listeningPartial: String? = nil
    var confirmText: String? = nil
}

struct EditPreset {
    var showDeleteConfirm = false
    var editingAmount = false
}

/// 第二层页面。页面最多两层：底部三个标签是第一层，这些都是第二层，左上角都有「返回」。
enum Route: Identifiable {
    case add(RecordKind, AddPreset)
    case voice(VoicePreset)
    case edit(LedgerEntry, EditPreset)
    case settings
    case onboarding(page: Int)
    case billPreview

    var id: String {
        switch self {
        case .add(let kind, _): return "add-\(kind.rawValue)"
        case .voice: return "voice"
        case .edit(let entry, _): return "edit-\(entry.uid.uuidString)"
        case .settings: return "settings"
        case .onboarding: return "onboarding"
        case .billPreview: return "bill"
        }
    }
}

enum UndoAction {
    case removeInserted(UUID)
    case restoreDeleted(EntryValues)
    case revertEdit(UUID, EntryValues)
}

struct ToastState: Identifiable {
    let id = UUID()
    var message: String
    var detail: String?
    var undo: UndoAction?
    var expires: Date
}

@MainActor
final class AppModel: ObservableObject {
    @Published var tab: AppTab = .home
    @Published var route: Route?
    @Published var toast: ToastState?

    /// 底部的大字提示。带撤销的会显示 10 秒。
    func showToast(_ message: String, detail: String? = nil, undo: UndoAction? = nil, seconds: Double = 10) {
        let toast = ToastState(message: message, detail: detail, undo: undo, expires: Date().addingTimeInterval(seconds))
        withAnimation(.easeOut(duration: 0.25)) {
            self.toast = toast
        }
        let spoken = [message, detail].compactMap { $0 }.joined(separator: "。")
        AccessibilityNotification.Announcement(spoken).post()
        let id = toast.id
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard let self, self.toast?.id == id else { return }
            withAnimation(.easeIn(duration: 0.25)) {
                self.toast = nil
            }
        }
    }

    func closeToast() {
        withAnimation(.easeIn(duration: 0.2)) {
            toast = nil
        }
    }

    /// 点「撤销」
    func undo(in context: ModelContext) {
        guard let action = toast?.undo else { return }
        let message: String
        switch action {
        case .removeInserted(let uid):
            if let entry = EntryStore.find(uid, in: context) {
                context.delete(entry)
            }
            message = "已撤销，这一笔没有记"
        case .restoreDeleted(let values):
            context.insert(LedgerEntry(values: values))
            message = "已撤销，这一笔又回来了"
        case .revertEdit(let uid, let values):
            EntryStore.find(uid, in: context)?.apply(values)
            message = "已撤销，改回原来的样子了"
        }
        try? context.save()
        Haptics.success()
        showToast(message, seconds: 4)
    }
}

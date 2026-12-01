import Foundation
import UserNotifications

/// 每天记账提醒（手机本地通知，不联网）
enum ReminderScheduler {
    static let identifier = "daily-reminder"

    static func authorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    /// 打开提醒：没问过就先问手机要不要允许，再排好每天的提醒。成功返回 true。
    @discardableResult
    static func enable(hour: Int, minute: Int) async -> Bool {
        let center = UNUserNotificationCenter.current()
        var status = await authorizationStatus()
        if status == .notDetermined {
            let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
            status = granted ? .authorized : .denied
        }
        guard status == .authorized || status == .provisional || status == .ephemeral else {
            return false
        }
        schedule(hour: hour, minute: minute)
        return true
    }

    static func schedule(hour: Int, minute: Int) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        let content = UNMutableNotificationContent()
        content.title = "该记账啦"
        content.body = "今天花了什么钱？打开「好好记账」，一分钟就记好。"
        content.sound = .default
        var components = DateComponents()
        components.hour = hour
        components.minute = minute
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
    }

    static func disable() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
    }

    /// 打开 App 时：已经允许过的话，按设置重新排一遍（不弹窗）
    static func refreshIfAllowed() async {
        let defaults = UserDefaults.standard
        let enabled = defaults.object(forKey: SettingsKeys.reminderEnabled) as? Bool ?? true
        guard enabled else {
            disable()
            return
        }
        let status = await authorizationStatus()
        guard status == .authorized || status == .provisional else { return }
        let hour = defaults.object(forKey: SettingsKeys.reminderHour) as? Int ?? 20
        let minute = defaults.object(forKey: SettingsKeys.reminderMinute) as? Int ?? 0
        schedule(hour: hour, minute: minute)
    }
}

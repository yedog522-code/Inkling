import Foundation
import SwiftData
import UserNotifications

/// 本地通知的正文在排定那一刻就固定下来。到点由系统投递，即使当时没有打开 App。
/// 这不是服务器推送。用户从多任务划掉 App 之后，已经排上的通知仍会响；
/// 还没完成的整理请求可能会失败，打开 App 可以重试。
@MainActor
final class NotificationScheduler {
    static let shared = NotificationScheduler()
    static let requestID = "inkling.daily"

    private let center: UNUserNotificationCenter

    init(center: UNUserNotificationCenter = .current()) {
        self.center = center
    }

    func reschedule() {
        Task { await rescheduleNow() }
    }

    func rescheduleNow(now: Date = .now, calendar: Calendar = .current) async {
        let settings = SettingsStore.shared
        guard settings.notificationsEnabled else {
            center.removePendingNotificationRequests(withIdentifiers: [Self.requestID])
            return
        }
        guard Self.allows(date: now, frequency: settings.frequency, calendar: calendar),
              let fireDate = Self.nextFireDate(
                hour: settings.notificationHour,
                minute: settings.notificationMinute,
                now: now,
                calendar: calendar
              )
        else {
            center.removePendingNotificationRequests(withIdentifiers: [Self.requestID])
            return
        }

        let ideas = (try? AppModel.container.mainContext.fetch(FetchDescriptor<Idea>())) ?? []
        let digest = DailyDigest.make(ideas: ideas.map(Self.digestIdea), on: now, calendar: calendar)
        guard let digest else {
            center.removePendingNotificationRequests(withIdentifiers: [Self.requestID])
            return
        }

        let allowed = await ensureAuthorization()
        guard allowed else {
            center.removePendingNotificationRequests(withIdentifiers: [Self.requestID])
            return
        }

        let content = UNMutableNotificationContent()
        content.title = digest.title
        content.body = digest.body
        content.sound = .default
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(identifier: Self.requestID, content: content, trigger: trigger)
        center.removePendingNotificationRequests(withIdentifiers: [Self.requestID])
        try? await center.add(request)
    }

    nonisolated static func allows(date: Date, frequency: NotificationFrequency, calendar: Calendar = .current) -> Bool {
        switch frequency {
        case .daily:
            return true
        case .weekdays:
            let weekday = calendar.component(.weekday, from: date)
            return (2 ... 6).contains(weekday)
        }
    }

    nonisolated static func nextFireDate(hour: Int, minute: Int, now: Date = .now, calendar: Calendar = .current) -> Date? {
        guard let fireDate = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: now) else {
            return nil
        }
        return fireDate > now ? fireDate : nil
    }

    private func ensureAuthorization() async -> Bool {
        let status = await center.notificationSettings().authorizationStatus
        switch status {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            do {
                let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
                if !granted {
                    SettingsStore.shared.notificationsEnabled = false
                }
                return granted
            } catch {
                SettingsStore.shared.notificationsEnabled = false
                return false
            }
        default:
            return false
        }
    }

    private static func digestIdea(_ idea: Idea) -> DigestIdea {
        DigestIdea(
            originalText: idea.originalText,
            category: idea.category,
            summary: idea.summary,
            nextStep: idea.nextStep,
            status: idea.status,
            createdAt: idea.createdAt
        )
    }
}

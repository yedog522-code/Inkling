import BackgroundTasks
import Foundation

/// 到通知时间前，系统如果愿意唤醒 App，就用最新的当天点子把本地通知重排一次。
/// BGAppRefresh 不保证准点执行。通知一旦排上，到点仍由系统投递。
enum BackgroundRefresh {
    static let taskID = "com.xiaopia.inkling.daily-refresh"

    static func register() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: taskID, using: nil) { task in
            guard let refresh = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            let work = Task { @MainActor in
                await NotificationScheduler.shared.rescheduleNow()
                scheduleNext()
            }
            refresh.expirationHandler = {
                work.cancel()
            }
            Task {
                await work.value
                refresh.setTaskCompleted(success: !work.isCancelled)
            }
        }
    }

    @MainActor
    static func scheduleNext(now: Date = .now, calendar: Calendar = .current) {
        let settings = SettingsStore.shared
        let request = BGAppRefreshTaskRequest(identifier: taskID)
        request.earliestBeginDate = earliestDate(
            hour: settings.notificationHour,
            minute: settings.notificationMinute,
            frequency: settings.frequency,
            now: now,
            calendar: calendar
        )
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: taskID)
        try? BGTaskScheduler.shared.submit(request)
    }

    static func earliestDate(
        hour: Int,
        minute: Int,
        frequency: NotificationFrequency,
        now: Date,
        calendar: Calendar
    ) -> Date {
        if NotificationScheduler.allows(date: now, frequency: frequency, calendar: calendar),
           let fireDate = NotificationScheduler.nextFireDate(hour: hour, minute: minute, now: now, calendar: calendar) {
            return max(fireDate.addingTimeInterval(-20 * 60), now.addingTimeInterval(60))
        }

        var day = now
        for _ in 0 ..< 8 {
            guard let nextDay = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = nextDay
            guard NotificationScheduler.allows(date: day, frequency: frequency, calendar: calendar),
                  let fireDate = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day)
            else {
                continue
            }
            return fireDate.addingTimeInterval(-20 * 60)
        }
        return now.addingTimeInterval(6 * 60 * 60)
    }
}

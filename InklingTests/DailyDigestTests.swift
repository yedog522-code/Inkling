import XCTest
@testable import Inkling

final class DailyDigestTests: XCTestCase {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }()

    func testSkipsWhenTodayHasNoIdeas() {
        let day = Date(timeIntervalSince1970: 1_700_000_000)
        XCTAssertNil(DailyDigest.make(ideas: [], on: day, calendar: calendar))

        let yesterday = calendar.date(byAdding: .day, value: -1, to: day)!
        let older = DigestIdea(
            originalText: "昨天的点子",
            category: "产品",
            summary: "旧总结",
            nextStep: "旧步骤",
            status: .succeeded,
            createdAt: yesterday
        )
        XCTAssertNil(DailyDigest.make(ideas: [older], on: day, calendar: calendar))
    }

    func testIncludesSummaryAndNextStep() {
        let day = Date(timeIntervalSince1970: 1_700_000_000)
        let idea = DigestIdea(
            originalText: "做一个输入优先的点子本",
            category: "产品",
            summary: "先把记下这件事做好",
            nextStep: "画出主界面",
            status: .succeeded,
            createdAt: day
        )
        let digest = DailyDigest.make(ideas: [idea], on: day, calendar: calendar)
        XCTAssertEqual(digest?.title, "今日闪念")
        XCTAssertTrue(digest?.body.contains("先把记下这件事做好") == true)
        XCTAssertTrue(digest?.body.contains("下一步：画出主界面") == true)
    }

    func testWeekdaysSkipWeekend() {
        var components = DateComponents()
        components.calendar = calendar
        components.timeZone = calendar.timeZone
        components.year = 2026
        components.month = 12
        components.day = 5
        components.hour = 12
        let saturday = components.date!
        XCTAssertFalse(NotificationScheduler.allows(date: saturday, frequency: .weekdays, calendar: calendar))
        XCTAssertTrue(NotificationScheduler.allows(date: saturday, frequency: .daily, calendar: calendar))
    }

    func testSearchMatchesOriginalTextAndIgnoresBlankQuery() {
        XCTAssertFalse(
            IdeaSearch.matches(originalText: "周末去散步", summary: "", category: "", nextStep: "", query: "  ")
        )
        XCTAssertTrue(
            IdeaSearch.matches(originalText: "周末去散步", summary: "", category: "", nextStep: "", query: "散步")
        )
        XCTAssertTrue(
            IdeaSearch.matches(originalText: "记一下", summary: "", category: "生活", nextStep: "把鞋准备好", query: "把鞋")
        )
        XCTAssertFalse(
            IdeaSearch.matches(originalText: "周末去散步", summary: "出门", category: "生活", nextStep: "准备", query: "开会")
        )
    }

    func testNextFireDateIsLaterToday() {
        var components = DateComponents()
        components.calendar = calendar
        components.timeZone = calendar.timeZone
        components.year = 2026
        components.month = 12
        components.day = 5
        components.hour = 10
        components.minute = 0
        let now = components.date!
        let fire = NotificationScheduler.nextFireDate(hour: 21, minute: 0, now: now, calendar: calendar)
        XCTAssertEqual(fire, calendar.date(bySettingHour: 21, minute: 0, second: 0, of: now))
        XCTAssertNil(NotificationScheduler.nextFireDate(hour: 9, minute: 0, now: now, calendar: calendar))
    }
}

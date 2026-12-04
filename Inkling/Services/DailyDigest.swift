import Foundation

struct DigestIdea: Equatable {
    var originalText: String
    var category: String
    var summary: String
    var nextStep: String
    var status: IdeaStatus
    var createdAt: Date
}

struct DailyDigestContent: Equatable {
    var title: String
    var body: String
}

enum DailyDigest {
    static func make(ideas: [DigestIdea], on day: Date, calendar: Calendar = .current) -> DailyDigestContent? {
        let todays = ideas
            .filter { calendar.isDate($0.createdAt, inSameDayAs: day) }
            .sorted { $0.createdAt < $1.createdAt }
        guard !todays.isEmpty else { return nil }

        var parts = ["共 \(todays.count) 条。"]
        for idea in todays.prefix(3) {
            switch idea.status {
            case .succeeded:
                let category = clip(idea.category, limit: 12)
                let summary = clip(idea.summary, limit: 40)
                let nextStep = clip(idea.nextStep, limit: 40)
                parts.append("\(category)：\(summary) 下一步：\(nextStep)")
            case .processing:
                parts.append("「\(clip(idea.originalText, limit: 18))」还在整理。下一步：打开闪念查看结果。")
            case .failed:
                parts.append("「\(clip(idea.originalText, limit: 18))」还没整理好。下一步：打开闪念重试。")
            }
        }
        if todays.count > 3 {
            parts.append("另外还有 \(todays.count - 3) 条。")
        }
        return DailyDigestContent(title: "今日闪念", body: String(parts.joined().prefix(220)))
    }

    private static func clip(_ text: String, limit: Int) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > limit else { return trimmed }
        return String(trimmed.prefix(limit)) + "…"
    }
}

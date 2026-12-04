import Foundation
import SwiftData

enum IdeaStatus: String, Codable, CaseIterable {
    case processing
    case succeeded
    case failed

    var title: String {
        switch self {
        case .processing:
            return "进行中"
        case .succeeded:
            return "成功"
        case .failed:
            return "失败"
        }
    }
}

@Model
final class Idea {
    var id: UUID
    var originalText: String
    var createdAt: Date
    var category: String
    var summary: String
    var nextStep: String
    var statusRaw: String
    var errorMessage: String

    var status: IdeaStatus {
        get { IdeaStatus(rawValue: statusRaw) ?? .processing }
        set { statusRaw = newValue.rawValue }
    }

    init(
        id: UUID = UUID(),
        originalText: String,
        createdAt: Date = .now,
        category: String = "",
        summary: String = "",
        nextStep: String = "",
        status: IdeaStatus = .processing,
        errorMessage: String = ""
    ) {
        self.id = id
        self.originalText = originalText
        self.createdAt = createdAt
        self.category = category
        self.summary = summary
        self.nextStep = nextStep
        self.statusRaw = status.rawValue
        self.errorMessage = errorMessage
    }
}

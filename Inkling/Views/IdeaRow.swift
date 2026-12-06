import SwiftUI

struct IdeaRow: View {
    let idea: Idea
    var onRetry: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                HStack(spacing: 6) {
                    if idea.status == .processing {
                        ProgressView()
                            .controlSize(.small)
                            .tint(Ink.inkSoft)
                    }
                    Text(idea.status.title)
                        .foregroundStyle(statusColor)
                }
                Spacer(minLength: 12)
                Text(IdeaTime.label(for: idea.createdAt))
                    .foregroundStyle(Ink.inkSoft)
            }
            .font(.caption)

            Text(idea.originalText)
                .font(Ink.serif(.title3))
                .foregroundStyle(Ink.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)

            detail("分类", idea.category)
            detail("总结", idea.summary)
            detail("下一步", idea.nextStep)

            if idea.status == .failed {
                if !idea.errorMessage.isEmpty {
                    Text(idea.errorMessage)
                        .font(.footnote)
                        .foregroundStyle(Ink.warn)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let onRetry {
                    Button("再试一次", action: onRetry)
                        .font(.subheadline)
                        .foregroundStyle(Ink.accent)
                        .buttonStyle(.plain)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var statusColor: Color {
        switch idea.status {
        case .processing:
            return Ink.inkSoft
        case .succeeded:
            return Ink.accent
        case .failed:
            return Ink.warn
        }
    }

    private func detail(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption)
                .foregroundStyle(Ink.inkSoft)
            Text(value.isEmpty ? "还没有" : value)
                .font(.subheadline)
                .foregroundStyle(value.isEmpty ? Ink.inkSoft : Ink.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

enum IdeaTime {
    static func label(for date: Date, now: Date = .now, calendar: Calendar = .current) -> String {
        let time = date.formatted(
            Date.FormatStyle(date: .omitted, time: .shortened)
                .locale(Locale(identifier: "zh-CN"))
        )
        if calendar.isDate(date, inSameDayAs: now) {
            return "今天 \(time)"
        }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(date, inSameDayAs: yesterday) {
            return "昨天 \(time)"
        }
        let day = date.formatted(
            Date.FormatStyle(date: .abbreviated, time: .omitted)
                .locale(Locale(identifier: "zh-CN"))
        )
        return "\(day) \(time)"
    }
}

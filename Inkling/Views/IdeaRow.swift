import SwiftUI

struct IdeaRow: View {
    let idea: Idea
    var onRetry: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                statusBadge
                Spacer(minLength: 8)
                Text(IdeaTime.label(for: idea.createdAt))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Text(idea.originalText)
                .font(.body)
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)

            detail("分类", idea.category)
            detail("总结", idea.summary)
            detail("下一步", idea.nextStep)

            if idea.status == .failed {
                if !idea.errorMessage.isEmpty {
                    Text(idea.errorMessage)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let onRetry {
                    Button("重试", action: onRetry)
                        .buttonStyle(.bordered)
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    private var statusBadge: some View {
        HStack(spacing: 6) {
            if idea.status == .processing {
                ProgressView()
                    .controlSize(.small)
            }
            Text(idea.status.title)
                .font(.caption.weight(.semibold))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .foregroundStyle(statusColor)
        .background(statusColor.opacity(0.15), in: Capsule())
    }

    private var statusColor: Color {
        switch idea.status {
        case .processing:
            return .secondary
        case .succeeded:
            return .green
        case .failed:
            return .red
        }
    }

    private func detail(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value.isEmpty ? "—" : value)
                .font(.subheadline)
                .foregroundStyle(.primary)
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

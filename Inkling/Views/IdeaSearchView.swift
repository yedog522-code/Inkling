import SwiftData
import SwiftUI

enum IdeaSearch {
    static func matches(originalText: String, summary: String, category: String, nextStep: String, query: String) -> Bool {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return false }
        return originalText.localizedStandardContains(needle)
            || summary.localizedStandardContains(needle)
            || category.localizedStandardContains(needle)
            || nextStep.localizedStandardContains(needle)
    }
}

struct IdeaSearchView: View {
    var query: String

    @Query(sort: \Idea.createdAt, order: .reverse) private var ideas: [Idea]

    var body: some View {
        NavigationStack {
            ScrollView {
                if trimmedQuery.isEmpty {
                    Text("输入几个字，找已经记下的闪念。")
                        .font(.subheadline)
                        .foregroundStyle(Ink.inkSoft)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 22)
                        .padding(.top, 28)
                } else if results.isEmpty {
                    Text("没有找到「\(trimmedQuery)」。")
                        .font(Ink.serif(.title3))
                        .foregroundStyle(Ink.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 22)
                        .padding(.top, 28)
                } else {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(results) { idea in
                            IdeaRow(idea: idea, onRetry: nil)
                                .padding(.vertical, 18)
                            if idea.id != results.last?.id {
                                Rectangle()
                                    .fill(Ink.line)
                                    .frame(height: 0.5)
                            }
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.bottom, 28)
                }
            }
            .background(Ink.paper)
            .navigationTitle("搜索")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var results: [Idea] {
        let needle = trimmedQuery
        guard !needle.isEmpty else { return [] }
        return ideas.filter { idea in
            IdeaSearch.matches(
                originalText: idea.originalText,
                summary: idea.summary,
                category: idea.category,
                nextStep: idea.nextStep,
                query: needle
            )
        }
    }
}

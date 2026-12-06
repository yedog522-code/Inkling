import SwiftData
import SwiftUI

struct IdeaSearchView: View {
    @Query(sort: \Idea.createdAt, order: .reverse) private var ideas: [Idea]
    @State private var query = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                if results.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(query.isEmpty ? "写下之后，可以在这里找。" : "没有找到。")
                            .font(Ink.serif(.title3))
                            .foregroundStyle(Ink.ink)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 24)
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
                    .padding(.bottom, 32)
                }
            }
            .background(Ink.paper)
            .navigationTitle("搜索")
            .navigationBarTitleDisplayMode(.large)
            .searchable(text: $query, prompt: "搜索闪念")
        }
    }

    private var results: [Idea] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        return ideas.filter { idea in
            idea.originalText.localizedStandardContains(trimmed)
                || idea.summary.localizedStandardContains(trimmed)
                || idea.category.localizedStandardContains(trimmed)
                || idea.nextStep.localizedStandardContains(trimmed)
        }
    }
}

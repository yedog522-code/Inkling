import SwiftData
import SwiftUI

struct CaptureView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Idea.createdAt, order: .reverse) private var ideas: [Idea]

    @State private var draft = ""
    @State private var saveError: String?
    @FocusState private var isDraftFocused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                composer
                ideaList
            }
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
            .background(Color(.systemGroupedBackground))
            .navigationTitle("闪念")
            .navigationBarTitleDisplayMode(.large)
            .alert("没能保存", isPresented: saveAlertPresented) {
                Button("好", role: .cancel) {}
            } message: {
                Text(saveError ?? "请再试一次。")
            }
        }
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 12) {
            ZStack(alignment: .topLeading) {
                TextEditor(text: $draft)
                    .focused($isDraftFocused)
                    .frame(minHeight: 120)
                    .scrollContentBackground(.hidden)
                    .font(.body)
                if draft.isEmpty {
                    Text("记下闪念…")
                        .foregroundStyle(.tertiary)
                        .padding(.top, 8)
                        .padding(.leading, 5)
                        .allowsHitTesting(false)
                }
            }

            HStack {
                Spacer()
                Button(action: submit) {
                    Text("记下")
                        .fontWeight(.semibold)
                        .padding(.horizontal, 6)
                }
                .buttonStyle(.borderedProminent)
                .disabled(trimmedDraft.isEmpty)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }

    private var ideaList: some View {
        List {
            if ideas.isEmpty {
                ContentUnavailableView(
                    "还没有闪念",
                    systemImage: "lightbulb",
                    description: Text("写下一句，点「记下」。")
                )
                .listRowBackground(Color.clear)
            } else {
                ForEach(ideas) { idea in
                    IdeaRow(idea: idea, onRetry: nil)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
    }

    private var trimmedDraft: String {
        draft.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var saveAlertPresented: Binding<Bool> {
        Binding(
            get: { saveError != nil },
            set: { if !$0 { saveError = nil } }
        )
    }

    private func submit() {
        let text = trimmedDraft
        guard !text.isEmpty else { return }
        let idea = Idea(originalText: text, status: .processing)
        modelContext.insert(idea)
        do {
            try modelContext.save()
            draft = ""
            isDraftFocused = false
        } catch {
            modelContext.delete(idea)
            saveError = "这条闪念没有保存下来，请再试一次。"
        }
    }
}

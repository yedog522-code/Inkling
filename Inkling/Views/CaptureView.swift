import SwiftData
import SwiftUI
import UIKit

struct CaptureView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Idea.createdAt, order: .reverse) private var ideas: [Idea]

    @State private var draft = ""
    @State private var saveError: String?
    @State private var speech = SpeechCapture()
    @State private var isRecording = false
    @State private var speechMessage: String?
    @State private var speechNeedsSettings = false
    @State private var prefixBeforeSpeech = ""
    @State private var applyingSpeech = false
    @State private var pressToken = UUID()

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
            if isRecording {
                Label("正在录音，松手结束", systemImage: "record.circle")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.red)
                    .symbolEffect(.pulse, options: .repeating)
                    .accessibilityAddTraits(.updatesFrequently)
            }

            ZStack(alignment: .topLeading) {
                ComposerTextView(
                    text: $draft,
                    isRecording: isRecording,
                    onHoldBegan: holdBegan,
                    onHoldEnded: holdEnded
                )
                .frame(minHeight: 120)

                if draft.isEmpty && !isRecording {
                    Text("记下闪念…")
                        .foregroundStyle(.tertiary)
                        .padding(.top, 8)
                        .padding(.leading, 8)
                        .allowsHitTesting(false)
                }
            }

            if let speechMessage {
                VStack(alignment: .leading, spacing: 6) {
                    Text(speechMessage)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                    if speechNeedsSettings {
                        Button("前往系统设置") {
                            openSystemSettings()
                        }
                        .font(.footnote.weight(.semibold))
                    }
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
                .disabled(trimmedDraft.isEmpty || isRecording)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .onChange(of: draft) { _, _ in
            if !applyingSpeech && !isRecording {
                speechMessage = nil
                speechNeedsSettings = false
            }
        }
    }

    private var ideaList: some View {
        List {
            if ideas.isEmpty {
                ContentUnavailableView(
                    "还没有闪念",
                    systemImage: "lightbulb",
                    description: Text("写下一句，或长按输入框说话。")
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

    private var voiceInputEnabled: Bool {
        let defaults = UserDefaults.standard
        guard defaults.object(forKey: SettingsKeys.voiceInputEnabled) != nil else { return true }
        return defaults.bool(forKey: SettingsKeys.voiceInputEnabled)
    }

    private var saveAlertPresented: Binding<Bool> {
        Binding(
            get: { saveError != nil },
            set: { if !$0 { saveError = nil } }
        )
    }

    private func holdBegan() {
        speechMessage = nil
        speechNeedsSettings = false
        guard voiceInputEnabled else {
            speechMessage = "语音输入已关闭。可以在设置里重新打开。"
            return
        }

        let token = UUID()
        pressToken = token
        prefixBeforeSpeech = draft
        speech.onPartial = { partial in
            guard pressToken == token else { return }
            applyingSpeech = true
            draft = SpeechText.merge(existing: prefixBeforeSpeech, transcript: partial)
            applyingSpeech = false
        }

        Task {
            if let pending = await speech.preparePermissionsIfNeeded() {
                show(pending)
                return
            }
            guard pressToken == token else {
                speech.cancel()
                return
            }
            let result = speech.start()
            guard pressToken == token else {
                speech.cancel()
                return
            }
            if case .recording = result {
                isRecording = true
            } else {
                show(result)
            }
        }
    }

    private func holdEnded() {
        pressToken = UUID()
        guard isRecording else { return }
        isRecording = false
        Task {
            let outcome = await speech.stop()
            guard !outcome.transcript.isEmpty else {
                speechMessage = outcome.errorMessage ?? "没有识别到内容，请再按住说一次。"
                speechNeedsSettings = false
                return
            }
            applyingSpeech = true
            draft = SpeechText.merge(existing: prefixBeforeSpeech, transcript: outcome.transcript)
            applyingSpeech = false
        }
    }

    private func show(_ result: SpeechStart) {
        switch result {
        case .recording:
            isRecording = true
        case .askAgain(let message), .failed(let message):
            speechMessage = message
            speechNeedsSettings = false
        case .denied(let message):
            speechMessage = message
            speechNeedsSettings = true
        }
    }

    private func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    private func submit() {
        let text = trimmedDraft
        guard !text.isEmpty, !isRecording else { return }
        let idea = Idea(originalText: text, status: .processing)
        modelContext.insert(idea)
        do {
            try modelContext.save()
            applyingSpeech = true
            draft = ""
            applyingSpeech = false
            speechMessage = nil
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        } catch {
            modelContext.delete(idea)
            saveError = "这条闪念没有保存下来，请再试一次。"
        }
    }
}

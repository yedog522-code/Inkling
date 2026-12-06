import SwiftData
import SwiftUI
import UIKit

enum IdeaScope {
    case today
    case all
}

struct CaptureView: View {
    var scope: IdeaScope = .all
    var showsComposer: Bool = true
    var showsSettingsLink: Bool = true

    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Environment(SettingsStore.self) private var settings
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
    @State private var refineAttempts: [UUID: Int] = [:]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                header
                if showsComposer {
                    composer
                }
                ideaList
            }
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
            .background(Ink.paper)
            .toolbar(.hidden, for: .navigationBar)
            .tint(Ink.accent)
            .task {
                refreshNotifications()
            }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active || phase == .background else { return }
                refreshNotifications()
            }
            .alert("没能保存", isPresented: saveAlertPresented) {
                Button("好", role: .cancel) {}
            } message: {
                Text(saveError ?? "请再试一次。")
            }
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(showsComposer ? "闪念" : "全部")
                .font(.system(size: 34, weight: .regular, design: .serif))
                .foregroundStyle(Ink.ink)
            Spacer()
            if showsSettingsLink {
                NavigationLink {
                    SettingsView()
                } label: {
                    Text("设置")
                        .font(.body)
                        .foregroundStyle(Ink.inkSoft)
                }
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 6)
        .padding(.bottom, 4)
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 16) {
            if isRecording {
                Text("正在听，松手即可。")
                    .font(.subheadline)
                    .foregroundStyle(Ink.accent)
                    .accessibilityAddTraits(.updatesFrequently)
            }

            ZStack(alignment: .topLeading) {
                ComposerTextView(
                    text: $draft,
                    isRecording: isRecording,
                    onHoldBegan: holdBegan,
                    onHoldEnded: holdEnded
                )
                .frame(minHeight: 132)

                if draft.isEmpty && !isRecording {
                    Text("想到什么，就写在这里。")
                        .font(Ink.serif(.title3))
                        .foregroundStyle(Ink.inkSoft.opacity(0.7))
                        .padding(.top, 4)
                        .allowsHitTesting(false)
                }
            }

            if let speechMessage {
                VStack(alignment: .leading, spacing: 8) {
                    Text(speechMessage)
                        .font(.footnote)
                        .foregroundStyle(Ink.warn)
                        .fixedSize(horizontal: false, vertical: true)
                    if speechNeedsSettings {
                        Button("去系统设置") {
                            openSystemSettings()
                        }
                        .font(.footnote)
                        .foregroundStyle(Ink.accent)
                    }
                }
            }

            HStack(alignment: .center) {
                Text(isRecording ? "松手结束" : "按住这里说话")
                    .font(.caption)
                    .foregroundStyle(Ink.inkSoft)
                Spacer()
                Button(action: submit) {
                    Text("记下")
                        .font(.body)
                        .foregroundStyle(canSubmit ? Ink.onAccent : Ink.onAccent.opacity(0.7))
                        .padding(.horizontal, 18)
                        .padding(.vertical, 8)
                        .background(Ink.accent.opacity(canSubmit ? 1 : 0.35), in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(!canSubmit)
            }
        }
        .padding(22)
        .background(Ink.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Ink.line, lineWidth: 0.5)
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .onChange(of: draft) { _, _ in
            if !applyingSpeech && !isRecording {
                speechMessage = nil
                speechNeedsSettings = false
            }
        }
    }

    private var ideaList: some View {
        ScrollView {
            if visibleIdeas.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text(scope == .today ? "今天还空着。" : "这里还空着。")
                        .font(Ink.serif(.title3))
                        .foregroundStyle(Ink.ink)
                    Text(showsComposer ? "写一句，或按住上面说话。" : "记下的话会出现在这里。")
                        .font(.subheadline)
                        .foregroundStyle(Ink.inkSoft)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.top, 28)
            } else {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(visibleIdeas) { idea in
                        IdeaRow(idea: idea) {
                            let id = idea.id
                            Task { await refine(id) }
                        }
                        .padding(.vertical, 18)
                        if idea.id != visibleIdeas.last?.id {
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
    }

    private var visibleIdeas: [Idea] {
        switch scope {
        case .all:
            return ideas
        case .today:
            return ideas.filter { Calendar.current.isDateInToday($0.createdAt) }
        }
    }

    private var canSubmit: Bool {
        !trimmedDraft.isEmpty && !isRecording
    }

    private var trimmedDraft: String {
        draft.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var voiceInputEnabled: Bool {
        settings.voiceInputEnabled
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
            speechMessage = "语音已经关上了。要说话的话，先到设置里打开。"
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
                speechMessage = outcome.errorMessage ?? "没有听清，请再按住说一次。"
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
            let id = idea.id
            applyingSpeech = true
            draft = ""
            applyingSpeech = false
            speechMessage = nil
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            Task { await refine(id) }
        } catch {
            modelContext.delete(idea)
            saveError = "这句话没能留下，请再试一次。"
        }
    }

    private func refine(_ id: UUID) async {
        let token = (refineAttempts[id] ?? 0) + 1
        refineAttempts[id] = token
        guard let current = idea(id: id) else { return }
        current.status = .processing
        current.errorMessage = ""
        try? modelContext.save()
        refreshNotifications()
        let text = current.originalText
        let request = settings.snapshot()

        let background = UIApplication.shared.beginBackgroundTask(withName: "inkling.refine") {
            Task { @MainActor in
                self.markExpired(id, token: token)
            }
        }
        let result = await AgentClient().analyze(text: text, settings: request)
        if background != .invalid {
            UIApplication.shared.endBackgroundTask(background)
        }

        guard refineAttempts[id] == token, let idea = idea(id: id) else { return }
        switch result {
        case .success(let value):
            idea.category = value.category
            idea.summary = value.summary
            idea.nextStep = value.nextStep
            idea.status = .succeeded
            idea.errorMessage = ""
        case .failure(let failure):
            idea.status = .failed
            idea.errorMessage = failure.message
        }
        try? modelContext.save()
        refreshNotifications()
    }

    private func refreshNotifications() {
        NotificationScheduler.shared.reschedule()
        BackgroundRefresh.scheduleNext()
    }

    private func markExpired(_ id: UUID, token: Int) {
        guard refineAttempts[id] == token, let idea = idea(id: id), idea.status == .processing else { return }
        idea.status = .failed
        idea.errorMessage = "整理超时，请重试。"
        try? modelContext.save()
        refreshNotifications()
    }

    private func idea(id: UUID) -> Idea? {
        let stored = (try? modelContext.fetch(FetchDescriptor<Idea>())) ?? []
        return stored.first { $0.id == id }
    }
}

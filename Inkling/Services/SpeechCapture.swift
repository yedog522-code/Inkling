import AVFoundation
import Foundation
import Speech

enum SpeechStart: Equatable {
    case recording
    case askAgain(String)
    case denied(String)
    case failed(String)
}

struct SpeechOutcome: Equatable {
    var transcript: String
    var errorMessage: String?
}

enum SpeechText {
    static func merge(existing: String, transcript: String) -> String {
        let spoken = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !spoken.isEmpty else { return existing }
        if existing.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return spoken
        }
        if let last = existing.last, last.isASCII, last.isLetter || last.isNumber {
            return existing + " " + spoken
        }
        return existing + spoken
    }
}

private enum SpeechCaptureError: LocalizedError {
    case microphoneUnavailable

    var errorDescription: String? {
        switch self {
        case .microphoneUnavailable:
            return "这台设备现在用不了麦克风。请换到 iPhone 上试，或检查系统是否允许使用麦克风。"
        }
    }
}

@MainActor
final class SpeechCapture {
    var onPartial: ((String) -> Void)?

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "zh-CN"))
    private let audioEngine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var latestTranscript = ""
    private var finalTranscript: String?
    private var recognitionError: String?
    private var tapInstalled = false
    private var sessionID = UUID()
    private(set) var isRecording = false

    func preparePermissionsIfNeeded() async -> SpeechStart? {
        let microphone = AVAudioApplication.shared.recordPermission
        let speech = SFSpeechRecognizer.authorizationStatus()
        guard microphone == .undetermined || speech == .notDetermined else { return nil }

        if microphone == .undetermined {
            _ = await Self.requestMicrophonePermission()
        }
        if SFSpeechRecognizer.authorizationStatus() == .notDetermined {
            await Self.requestSpeechPermission()
        }
        return .askAgain("请再按住这里说一次。")
    }

    func start() -> SpeechStart {
        if isRecording { return .recording }

        let microphone = AVAudioApplication.shared.recordPermission
        let speech = SFSpeechRecognizer.authorizationStatus()
        if microphone == .denied || speech == .denied || speech == .restricted {
            return .denied("要把说话记成文字，需要允许麦克风和语音识别。请到系统设置里为闪念打开这两项。")
        }
        if microphone != .granted || speech != .authorized {
            return .askAgain("请再按住这里说一次。")
        }
        guard let recognizer, recognizer.isAvailable else {
            return .failed("现在听不了。请确认网络，或稍后再试。")
        }

        latestTranscript = ""
        finalTranscript = nil
        recognitionError = nil

        do {
            try startEngine(using: recognizer)
            isRecording = true
            return .recording
        } catch let error as SpeechCaptureError {
            tearDownEngine()
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            return .failed(error.localizedDescription)
        } catch {
            tearDownEngine()
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            return .failed("没有开始录音，请再试一次。")
        }
    }

    func stop() async -> SpeechOutcome {
        guard isRecording || request != nil else {
            return SpeechOutcome(transcript: "", errorMessage: nil)
        }
        let stoppingTask = task
        let stoppingRequest = request
        let stoppingSession = sessionID
        task = nil
        request = nil
        isRecording = false
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        stoppingRequest?.endAudio()
        removeTap()

        let deadline = Date().addingTimeInterval(1.2)
        while finalTranscript == nil && recognitionError == nil && Date() < deadline && sessionID == stoppingSession {
            try? await Task.sleep(nanoseconds: 100_000_000)
        }

        let transcript = (finalTranscript ?? latestTranscript).trimmingCharacters(in: .whitespacesAndNewlines)
        let errorMessage = transcript.isEmpty ? (recognitionError ?? "没有听清，请再按住说一次。") : nil
        stoppingTask?.cancel()
        if sessionID == stoppingSession {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
        return SpeechOutcome(transcript: transcript, errorMessage: errorMessage)
    }

    func cancel() {
        sessionID = UUID()
        isRecording = false
        task?.cancel()
        task = nil
        tearDownEngine()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func startEngine(using recognizer: SFSpeechRecognizer) throws {
        sessionID = UUID()
        let sessionToken = sessionID
        task?.cancel()
        task = nil
        tearDownEngine()

        let session = AVAudioSession.sharedInstance()
        try session.setCategory(
            .playAndRecord,
            mode: .default,
            options: [.duckOthers, .defaultToSpeaker, .allowBluetoothHFP]
        )
        try? session.setAllowHapticsAndSystemSoundsDuringRecording(true)
        try session.setActive(true, options: .notifyOthersOnDeactivation)

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.taskHint = .dictation
        let onDevice = recognizer.supportsOnDeviceRecognition
        request.requiresOnDeviceRecognition = onDevice
        request.addsPunctuation = !onDevice
        self.request = request

        let input = audioEngine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            throw SpeechCaptureError.microphoneUnavailable
        }

        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }
        tapInstalled = true
        audioEngine.prepare()
        try audioEngine.start()

        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            let text = result?.bestTranscription.formattedString
            let isFinal = result?.isFinal ?? false
            let message = error.map(Self.describe)
            Task { @MainActor in
                guard let self, self.sessionID == sessionToken else { return }
                if let text, !text.isEmpty {
                    self.latestTranscript = text
                    self.recognitionError = nil
                    if isFinal {
                        self.finalTranscript = text
                    }
                    self.onPartial?(text)
                }
                if let message, self.finalTranscript == nil, text?.isEmpty != false {
                    self.recognitionError = message
                }
            }
        }
    }

    private func tearDownEngine() {
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        removeTap()
        request = nil
    }

    private func removeTap() {
        guard tapInstalled else { return }
        audioEngine.inputNode.removeTap(onBus: 0)
        tapInstalled = false
    }

    private static func requestMicrophonePermission() async -> Bool {
        await withCheckedContinuation { continuation in
            AVAudioApplication.requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
    }

    private static func requestSpeechPermission() async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            SFSpeechRecognizer.requestAuthorization { _ in
                continuation.resume()
            }
        }
    }

    private static func describe(_ error: Error) -> String {
        let nsError = error as NSError
        if nsError.domain == "kAFAssistantErrorDomain" {
            return "没有听清，请再按住说一次。"
        }
        return "没有听清，请再试一次。"
    }
}

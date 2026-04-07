import Foundation
import Speech
import AVFoundation
import AppKit

final class VoiceRecorder: ObservableObject {
    static let shared = VoiceRecorder()

    @Published var isRecording = false
    @Published var transcript: String = ""
    @Published var permissionGranted: Bool = false
    @Published var lastError: String?

    private let audioEngine = AVAudioEngine()
    private let recognizer: SFSpeechRecognizer? = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var onTranscriptUpdate: ((String) -> Void)?

    private init() {
        permissionGranted = SFSpeechRecognizer.authorizationStatus() == .authorized
    }

    func requestPermission(completion: @escaping (Bool) -> Void) {
        SFSpeechRecognizer.requestAuthorization { status in
            DispatchQueue.main.async {
                let granted = status == .authorized
                self.permissionGranted = granted
                completion(granted)
            }
        }
    }

    func startRecording(onUpdate: @escaping (String) -> Void) {
        guard !isRecording else { return }
        guard let recognizer = recognizer, recognizer.isAvailable else {
            lastError = "speech recognition unavailable"
            return
        }

        // Cancel any existing task
        task?.cancel()
        task = nil
        transcript = ""
        lastError = nil
        onTranscriptUpdate = onUpdate

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }
        self.request = request

        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)

        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            self?.request?.append(buffer)
        }

        audioEngine.prepare()
        do {
            try audioEngine.start()
        } catch {
            lastError = "audio engine start failed: \(error.localizedDescription)"
            return
        }

        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            guard let self = self else { return }
            DispatchQueue.main.async {
                if let result = result {
                    self.transcript = result.bestTranscription.formattedString
                    self.onTranscriptUpdate?(self.transcript)
                }
                if let error = error {
                    self.lastError = error.localizedDescription
                }
            }
        }

        isRecording = true
    }

    @discardableResult
    func stopRecording() -> String {
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.finish()
        request = nil
        task = nil
        let result = transcript
        isRecording = false
        return result
    }
}

import AVFoundation
import Foundation
import Speech

@MainActor
final class SpeechInputController: ObservableObject {
    @Published private(set) var isListening = false
    @Published private(set) var audioLevel: CGFloat = 0
    @Published private(set) var errorMessage: String?

    var onTranscriptUpdate: ((String) -> Void)?

    private var audioEngine: AVAudioEngine?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let recognizer = SFSpeechRecognizer(locale: Locale.current) ?? SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private var prefixText = ""
    private var sessionToken = UUID()

    func toggle(currentText: String) {
        if isListening {
            stop()
        } else {
            Task { await start(currentText: currentText) }
        }
    }

    func start(currentText: String) async {
        guard !isListening else { return }
        errorMessage = nil
        prefixText = currentText.trimmingCharacters(in: .whitespacesAndNewlines)

        let micGranted = await requestMicrophonePermission()
        guard micGranted else {
            errorMessage = "Enable Microphone access for miniGem in System Settings → Privacy & Security."
            return
        }

        let speechStatus = await requestSpeechPermission()
        guard speechStatus == .authorized else {
            errorMessage = "Enable Speech Recognition for miniGem in System Settings → Privacy & Security."
            return
        }

        guard let recognizer, recognizer.isAvailable else {
            errorMessage = "Speech recognition is temporarily unavailable."
            return
        }

        stop()

        let engine = AVAudioEngine()
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        if #available(macOS 13.0, *) {
            request.addsPunctuation = true
        }

        let inputNode = engine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        guard format.channelCount > 0, format.sampleRate > 0 else {
            errorMessage = "No active microphone input device found."
            return
        }

        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            request.append(buffer)
            let level = Self.computeNormalizedLevel(from: buffer)
            Task { @MainActor [weak self] in
                guard let self, self.isListening else { return }
                // Smooth attack/decay for fluid Siri-like reactivity
                let factor: CGFloat = level > self.audioLevel ? 0.42 : 0.18
                self.audioLevel = self.audioLevel + (level - self.audioLevel) * factor
            }
        }

        do {
            engine.prepare()
            try engine.start()
        } catch {
            inputNode.removeTap(onBus: 0)
            errorMessage = "Couldn’t start audio capture: \(error.localizedDescription)"
            return
        }

        audioEngine = engine
        recognitionRequest = request
        let token = UUID()
        sessionToken = token
        isListening = true
        audioLevel = 0.08

        recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            Task { @MainActor [weak self] in
                guard let self, self.isListening, self.sessionToken == token else { return }
                if let result {
                    let spoken = result.bestTranscription.formattedString
                    let combined: String
                    if self.prefixText.isEmpty {
                        combined = spoken
                    } else if spoken.isEmpty {
                        combined = self.prefixText
                    } else {
                        combined = "\(self.prefixText) \(spoken)"
                    }
                    self.onTranscriptUpdate?(combined)
                    if result.isFinal {
                        self.stop()
                    }
                }
                if let error, self.isListening, self.sessionToken == token {
                    let nsError = error as NSError
                    // Ignore benign cancellation errors when user stops manually
                    if nsError.code != 216 && nsError.code != 1110 {
                        self.errorMessage = error.localizedDescription
                    }
                    self.stop()
                }
            }
        }
    }

    func stop() {
        sessionToken = UUID()
        if let engine = audioEngine {
            if engine.isRunning {
                engine.stop()
            }
            engine.inputNode.removeTap(onBus: 0)
        }
        audioEngine = nil
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil
        isListening = false
        audioLevel = 0
    }

    private func requestMicrophonePermission() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            return true
        case .notDetermined:
            return await withCheckedContinuation { continuation in
                AVCaptureDevice.requestAccess(for: .audio) { granted in
                    continuation.resume(returning: granted)
                }
            }
        default:
            return false
        }
    }

    private func requestSpeechPermission() async -> SFSpeechRecognizerAuthorizationStatus {
        let status = SFSpeechRecognizer.authorizationStatus()
        if status != .notDetermined { return status }
        return await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { newStatus in
                continuation.resume(returning: newStatus)
            }
        }
    }

    private nonisolated static func computeNormalizedLevel(from buffer: AVAudioPCMBuffer) -> CGFloat {
        guard let channelData = buffer.floatChannelData?[0] else { return 0 }
        let frameLength = Int(buffer.frameLength)
        guard frameLength > 0 else { return 0 }
        var sumSquares: Float = 0
        for i in 0..<frameLength {
            let sample = channelData[i]
            sumSquares += sample * sample
        }
        let rms = sqrt(sumSquares / Float(frameLength))
        // Convert RMS to perceptual dB scale (-52 dB ... -8 dB -> 0 ... 1)
        let db = 20 * log10(max(rms, 1e-6))
        let normalized = (db + 52) / 44
        return CGFloat(min(max(normalized, 0), 1))
    }
}

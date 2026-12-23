import Accelerate
import AVFoundation
import Foundation
import Speech

/// Isolated audio level publisher so live Siri glow/waveform animations don't re-render the overlay thread.
@MainActor
final class AudioLevelMeter: ObservableObject {
    @Published private(set) var level: CGFloat = 0
    private(set) var samples = [CGFloat](repeating: 0, count: 5)

    func record(_ value: CGFloat) {
        for i in 1..<samples.count { samples[i - 1] = samples[i] }
        samples[samples.count - 1] = value
        level += (value - level) * (value > level ? 0.7 : 0.35)
    }

    func reset() {
        for i in samples.indices { samples[i] = 0 }
        level = 0
    }
}

@MainActor
final class SpeechInputController: ObservableObject {
    @Published private(set) var isListening = false
    @Published private(set) var errorMessage: String?
    var isActive: Bool { isListening || startTask != nil }

    let levelMeter = AudioLevelMeter()

    var onTranscriptUpdate: ((String) -> Void)?

    private var audioEngine: AVAudioEngine?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var configChangeObserver: NSObjectProtocol?
    private var startTask: Task<Void, Never>?
    private lazy var recognizer: SFSpeechRecognizer? = SFSpeechRecognizer(locale: Locale.current) ?? SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private var prefixText = ""
    private var sessionToken = UUID()

    deinit {
        if let observer = configChangeObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        startTask?.cancel()
        audioEngine?.stop()
        audioEngine?.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
    }

    func clearError() {
        errorMessage = nil
    }

    func toggle(currentText: String) {
        if isActive {
            stop()
        } else {
            let token = UUID()
            sessionToken = token
            startTask = Task { [weak self] in
                await self?.start(currentText: currentText, token: token)
            }
        }
    }

    private func start(currentText: String, token: UUID) async {
        defer {
            if sessionToken == token {
                startTask = nil
            }
        }
        guard !isListening, !Task.isCancelled, sessionToken == token else { return }
        errorMessage = nil
        prefixText = currentText.trimmingCharacters(in: .whitespacesAndNewlines)

        let micGranted = await requestMicrophonePermission()
        guard !Task.isCancelled, sessionToken == token else { return }
        guard micGranted else {
            errorMessage = "Enable Microphone access for miniGem in System Settings → Privacy & Security."
            return
        }

        let speechStatus = await requestSpeechPermission()
        guard !Task.isCancelled, sessionToken == token else { return }
        guard speechStatus == .authorized else {
            errorMessage = "Enable Speech Recognition for miniGem in System Settings → Privacy & Security."
            return
        }

        guard let recognizer, recognizer.isAvailable else {
            errorMessage = "Speech recognition is temporarily unavailable."
            return
        }

        teardownEngine()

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

        let meter = levelMeter
        let weakSelfBox = WeakBox(self)
        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
            let level = Self.computeNormalizedLevel(from: buffer)
            Task { @MainActor in
                guard let controller = weakSelfBox.value,
                      controller.isListening,
                      controller.sessionToken == token else { return }
                meter.record(level)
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
        isListening = true
        levelMeter.reset()

        configChangeObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: engine,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isListening, self.sessionToken == token else { return }
                self.stop()
            }
        }

        recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            // Extract Sendable values off the callback thread before hopping to @MainActor
            let spoken = result?.bestTranscription.formattedString
            let isFinal = result?.isFinal ?? false
            let errInfo: (domain: String, code: Int, message: String)? = error.map {
                let ns = $0 as NSError
                return (ns.domain, ns.code, ns.localizedDescription)
            }

            Task { @MainActor [weak self] in
                guard let self, self.isListening, self.sessionToken == token else { return }
                if let spoken {
                    let combined: String
                    if self.prefixText.isEmpty {
                        combined = spoken
                    } else if spoken.isEmpty {
                        combined = self.prefixText
                    } else {
                        combined = "\(self.prefixText) \(spoken)"
                    }
                    self.onTranscriptUpdate?(combined)
                    if isFinal {
                        self.stop()
                    }
                }
                if let errInfo, self.isListening, self.sessionToken == token {
                    // Ignore benign cancellation / no-speech errors when user stops manually
                    let isBenignCancel = (errInfo.domain == "kAFAssistantErrorDomain" || errInfo.domain == "kLSRErrorDomain")
                        && (errInfo.code == 216 || errInfo.code == 1110 || errInfo.code == 301)
                    if !isBenignCancel && errInfo.code != 216 && errInfo.code != 1110 {
                        self.errorMessage = errInfo.message
                    }
                    self.stop()
                }
            }
        }
    }

    func stop() {
        sessionToken = UUID()
        startTask?.cancel()
        startTask = nil
        teardownEngine()
        isListening = false
        levelMeter.reset()
    }

    private func teardownEngine() {
        if let observer = configChangeObserver {
            NotificationCenter.default.removeObserver(observer)
            configChangeObserver = nil
        }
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
    }

    private func requestMicrophonePermission() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            return true
        case .notDetermined:
            return await AVCaptureDevice.requestAccess(for: .audio)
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
        let frameLength = Int(buffer.frameLength)
        guard frameLength > 0 else { return 0 }
        // Use the strongest input channel, including interfaces with a silent first channel.
        let stride = buffer.stride
        var rms: Float = 0
        for channel in 0..<Int(buffer.format.channelCount) {
            if let data = buffer.floatChannelData {
                var value: Float = 0
                vDSP_rmsqv(data[channel], stride, &value, vDSP_Length(frameLength))
                rms = max(rms, value)
            } else if let data = buffer.int16ChannelData {
                rms = max(rms, integerRMS(data[channel], frames: frameLength, stride: stride))
            } else if let data = buffer.int32ChannelData {
                rms = max(rms, integerRMS(data[channel], frames: frameLength, stride: stride))
            }
        }

        // Give quiet speech room to move while keeping the noise floor flat.
        let db = 20 * log10(max(rms, 1e-6))
        return CGFloat(min(max((db + 60) / 42, 0), 1))
    }

    private nonisolated static func integerRMS<T: FixedWidthInteger>(
        _ samples: UnsafePointer<T>, frames: Int, stride: Int
    ) -> Float {
        var power: Float = 0
        for i in 0..<frames {
            let sample = Float(samples[i * stride])
            power += sample * sample
        }
        return sqrt(power / Float(frames)) / Float(T.max)
    }
}

private final class WeakBox<T: AnyObject>: @unchecked Sendable {
    weak var value: T?
    init(_ value: T) { self.value = value }
}

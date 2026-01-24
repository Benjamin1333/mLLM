import Foundation
import Speech
import AVFoundation

/// Service for speech-to-text conversion using Apple's Speech Framework
@MainActor
final class SpeechToTextService: ObservableObject {
    // MARK: - Published Properties

    @Published private(set) var isListening = false
    @Published private(set) var transcript = ""
    @Published private(set) var authorizationStatus: SFSpeechRecognizerAuthorizationStatus = .notDetermined
    @Published private(set) var error: SpeechError?

    // MARK: - Private Properties

    private var speechRecognizer: SFSpeechRecognizer?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var audioEngine: AVAudioEngine?

    private var currentLanguage: SupportedLanguage

    // MARK: - Initialization

    init(language: SupportedLanguage = .german) {
        self.currentLanguage = language
        setupRecognizer(for: language)
    }

    // MARK: - Public Methods

    /// Request authorization for speech recognition and microphone
    func requestAuthorization() async -> Bool {
        // Request speech recognition authorization
        let speechStatus = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }

        authorizationStatus = speechStatus

        guard speechStatus == .authorized else {
            error = .authorizationDenied
            return false
        }

        // Request microphone authorization
        let micStatus: Bool
        if #available(iOS 17.0, *) {
            micStatus = await AVAudioApplication.requestRecordPermission()
        } else {
            micStatus = await withCheckedContinuation { continuation in
                AVAudioSession.sharedInstance().requestRecordPermission { granted in
                    continuation.resume(returning: granted)
                }
            }
        }

        guard micStatus else {
            error = .microphoneAccessDenied
            return false
        }

        return true
    }

    /// Change the recognition language
    func setLanguage(_ language: SupportedLanguage) {
        guard language != currentLanguage else { return }
        currentLanguage = language
        setupRecognizer(for: language)
    }

    /// Start listening and transcribing speech
    func startListening() async throws {
        // Clean up any existing session
        await stopListening()

        guard authorizationStatus == .authorized else {
            let authorized = await requestAuthorization()
            guard authorized else {
                throw SpeechError.authorizationDenied
            }
        }

        guard let recognizer = speechRecognizer, recognizer.isAvailable else {
            throw SpeechError.recognizerNotAvailable
        }

        // Configure audio session
        try configureAudioSession()

        // Create audio engine
        audioEngine = AVAudioEngine()
        guard let audioEngine = audioEngine else {
            throw SpeechError.audioEngineError
        }

        // Create recognition request
        recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
        guard let recognitionRequest = recognitionRequest else {
            throw SpeechError.requestCreationFailed
        }

        recognitionRequest.shouldReportPartialResults = true
        recognitionRequest.taskHint = .dictation

        // Enable on-device recognition if available (for privacy)
        if #available(iOS 13, *) {
            recognitionRequest.requiresOnDeviceRecognition = recognizer.supportsOnDeviceRecognition
        }

        // Get input node
        let inputNode = audioEngine.inputNode
        let recordingFormat = inputNode.outputFormat(forBus: 0)

        // Install tap on input node
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { [weak self] buffer, _ in
            self?.recognitionRequest?.append(buffer)
        }

        // Start audio engine
        audioEngine.prepare()
        try audioEngine.start()

        // Start recognition task
        transcript = ""
        isListening = true
        error = nil

        recognitionTask = recognizer.recognitionTask(with: recognitionRequest) { [weak self] result, error in
            Task { @MainActor in
                guard let self = self else { return }

                if let result = result {
                    self.transcript = result.bestTranscription.formattedString
                }

                if let error = error {
                    // Check if it's just end of speech
                    let nsError = error as NSError
                    if nsError.domain == "kAFAssistantErrorDomain" && nsError.code == 1110 {
                        // User stopped speaking - this is expected
                        return
                    }
                    self.error = .recognitionFailed(error.localizedDescription)
                }

                if result?.isFinal == true {
                    await self.stopListening()
                }
            }
        }
    }

    /// Stop listening and finalize transcript
    func stopListening() async {
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()

        audioEngine?.stop()
        audioEngine?.inputNode.removeTap(onBus: 0)

        recognitionRequest = nil
        recognitionTask = nil
        audioEngine = nil

        isListening = false
    }

    /// Get the final transcript and reset
    func finalizeAndReset() -> String {
        let finalTranscript = transcript
        transcript = ""
        return finalTranscript
    }

    // MARK: - Private Methods

    private func setupRecognizer(for language: SupportedLanguage) {
        let locale = Locale(identifier: language.rawValue)
        speechRecognizer = SFSpeechRecognizer(locale: locale)
    }

    private func configureAudioSession() throws {
        let audioSession = AVAudioSession.sharedInstance()

        try audioSession.setCategory(
            .playAndRecord,
            mode: .default,
            options: [.defaultToSpeaker, .allowBluetooth, .duckOthers]
        )

        try audioSession.setActive(true, options: .notifyOthersOnDeactivation)
    }
}

// MARK: - Speech Errors

enum SpeechError: LocalizedError {
    case authorizationDenied
    case microphoneAccessDenied
    case recognizerNotAvailable
    case audioEngineError
    case requestCreationFailed
    case recognitionFailed(String)

    var errorDescription: String? {
        switch self {
        case .authorizationDenied:
            return "Speech recognition permission denied. Please enable in Settings."
        case .microphoneAccessDenied:
            return "Microphone access denied. Please enable in Settings."
        case .recognizerNotAvailable:
            return "Speech recognizer is not available for the selected language."
        case .audioEngineError:
            return "Failed to initialize audio engine."
        case .requestCreationFailed:
            return "Failed to create speech recognition request."
        case .recognitionFailed(let message):
            return "Recognition failed: \(message)"
        }
    }
}

// MARK: - Language Detection Extension

extension SpeechToTextService {
    /// Detect language from text (simple heuristic)
    static func detectLanguage(from text: String) -> SupportedLanguage {
        // German-specific patterns
        let germanPatterns = [
            "\\b(der|die|das|ein|eine|und|ist|sind|haben|werden|nicht|ich|du|er|sie|es|wir|ihr)\\b",
            "\\b(ß|ü|ö|ä)\\b",
            "\\b(bitte|danke|hallo|guten|morgen|abend|nacht)\\b"
        ]

        let lowercased = text.lowercased()

        for pattern in germanPatterns {
            if let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) {
                let range = NSRange(lowercased.startIndex..., in: lowercased)
                if regex.firstMatch(in: lowercased, options: [], range: range) != nil {
                    return .german
                }
            }
        }

        return .english
    }
}

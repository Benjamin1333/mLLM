import Foundation
import AVFoundation

/// Service for text-to-speech using Apple's AVSpeechSynthesizer
@MainActor
final class TextToSpeechService: NSObject, ObservableObject {
    // MARK: - Published Properties

    @Published private(set) var isSpeaking = false
    @Published private(set) var currentUtterance: String?
    @Published private(set) var progress: Float = 0

    // MARK: - Private Properties

    private let synthesizer = AVSpeechSynthesizer()
    private var currentLanguage: SupportedLanguage
    private var speechRate: Float = AVSpeechUtteranceDefaultSpeechRate
    private var volume: Float = 1.0

    // Continuation for async speak completion
    private var speakContinuation: CheckedContinuation<Void, Never>?

    // MARK: - Initialization

    override init() {
        self.currentLanguage = .german
        super.init()
        synthesizer.delegate = self
    }

    init(language: SupportedLanguage) {
        self.currentLanguage = language
        super.init()
        synthesizer.delegate = self
    }

    // MARK: - Public Methods

    /// Set the language for speech synthesis
    func setLanguage(_ language: SupportedLanguage) {
        currentLanguage = language
    }

    /// Set the speech rate (0.0 - 1.0)
    func setSpeechRate(_ rate: Float) {
        speechRate = max(AVSpeechUtteranceMinimumSpeechRate,
                         min(AVSpeechUtteranceMaximumSpeechRate, rate))
    }

    /// Speak the given text
    func speak(_ text: String, language: SupportedLanguage? = nil) async {
        // Stop any ongoing speech
        stop()

        let languageToUse = language ?? currentLanguage

        // Configure audio session for playback
        do {
            try configureAudioSession()
        } catch {
            print("[TTS] Audio session configuration failed: \(error)")
        }

        // Create utterance
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: languageToUse.rawValue)
        utterance.rate = speechRate
        utterance.volume = volume
        utterance.pitchMultiplier = 1.0
        utterance.preUtteranceDelay = 0.1
        utterance.postUtteranceDelay = 0.1

        // Use premium voice if available
        if let premiumVoice = findBestVoice(for: languageToUse) {
            utterance.voice = premiumVoice
        }

        currentUtterance = text
        isSpeaking = true
        progress = 0

        // Speak and wait for completion
        await withCheckedContinuation { continuation in
            speakContinuation = continuation
            synthesizer.speak(utterance)
        }
    }

    /// Stop speaking
    func stop() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        resetState()
    }

    /// Pause speaking
    func pause() {
        if synthesizer.isSpeaking {
            synthesizer.pauseSpeaking(at: .word)
        }
    }

    /// Continue speaking
    func continueSpeaking() {
        synthesizer.continueSpeaking()
    }

    // MARK: - Private Methods

    private func configureAudioSession() throws {
        let audioSession = AVAudioSession.sharedInstance()
        try audioSession.setCategory(
            .playback,
            mode: .spokenContent,
            options: [.duckOthers]
        )
        try audioSession.setActive(true)
    }

    private func findBestVoice(for language: SupportedLanguage) -> AVSpeechSynthesisVoice? {
        let voices = AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix(language.languageCode) }

        // Prefer premium/enhanced voices
        let premiumVoice = voices.first { $0.quality == .premium }
        if let premium = premiumVoice {
            return premium
        }

        // Fall back to enhanced voice
        let enhancedVoice = voices.first { $0.quality == .enhanced }
        if let enhanced = enhancedVoice {
            return enhanced
        }

        // Use default voice for language
        return AVSpeechSynthesisVoice(language: language.rawValue)
    }

    private func resetState() {
        isSpeaking = false
        currentUtterance = nil
        progress = 0

        // Resume continuation if still waiting
        speakContinuation?.resume()
        speakContinuation = nil
    }
}

// MARK: - AVSpeechSynthesizerDelegate

extension TextToSpeechService: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        didStart utterance: AVSpeechUtterance
    ) {
        Task { @MainActor in
            isSpeaking = true
        }
    }

    nonisolated func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        didFinish utterance: AVSpeechUtterance
    ) {
        Task { @MainActor in
            resetState()
        }
    }

    nonisolated func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        didCancel utterance: AVSpeechUtterance
    ) {
        Task { @MainActor in
            resetState()
        }
    }

    nonisolated func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        willSpeakRangeOfSpeechString characterRange: NSRange,
        utterance: AVSpeechUtterance
    ) {
        Task { @MainActor in
            let totalLength = Float(utterance.speechString.count)
            let currentPosition = Float(characterRange.location + characterRange.length)
            progress = totalLength > 0 ? currentPosition / totalLength : 0
        }
    }
}

// MARK: - Available Voices Extension

extension TextToSpeechService {
    /// Get list of available voices for a language
    static func availableVoices(for language: SupportedLanguage) -> [AVSpeechSynthesisVoice] {
        AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix(language.languageCode) }
            .sorted { $0.quality.rawValue > $1.quality.rawValue }
    }

    /// Get all supported language codes
    static var supportedLanguages: [String] {
        Set(AVSpeechSynthesisVoice.speechVoices().map { $0.language })
            .sorted()
    }
}

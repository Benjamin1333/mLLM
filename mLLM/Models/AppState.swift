import Foundation

/// Represents the current state of the voice assistant
enum AssistantState: Equatable {
    case idle
    case listening
    case thinking
    case speaking
    case error(String)

    var displayText: String {
        switch self {
        case .idle:
            return "Tap to speak"
        case .listening:
            return "Listening..."
        case .thinking:
            return "Thinking..."
        case .speaking:
            return "Speaking..."
        case .error(let message):
            return "Error: \(message)"
        }
    }

    var isActive: Bool {
        switch self {
        case .listening, .thinking, .speaking:
            return true
        default:
            return false
        }
    }
}

/// Supported languages for speech recognition and synthesis
enum SupportedLanguage: String, CaseIterable, Identifiable {
    case german = "de-DE"
    case english = "en-US"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .german:
            return "Deutsch"
        case .english:
            return "English"
        }
    }

    var languageCode: String {
        switch self {
        case .german:
            return "de"
        case .english:
            return "en"
        }
    }
}

/// Configuration for the LLM
struct LLMConfiguration {
    var modelPath: String?
    var contextSize: Int = 2048
    var maxTokens: Int = 512
    var temperature: Float = 0.7
    var topP: Float = 0.9
    var repeatPenalty: Float = 1.1

    /// Default configuration optimized for memory efficiency
    static let `default` = LLMConfiguration()

    /// Memory-constrained configuration for lower-end devices
    static let lowMemory = LLMConfiguration(
        contextSize: 1024,
        maxTokens: 256
    )
}

/// App-wide settings
struct AppSettings {
    var language: SupportedLanguage = .german
    var llmConfig: LLMConfiguration = .default
    var autoSpeak: Bool = true
    var hapticFeedback: Bool = true
    var maxConversationTurns: Int = 10
    var toolsEnabled: Bool = true
}

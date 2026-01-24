import Foundation

/// Represents a single message in the chat conversation
struct ChatMessage: Identifiable, Equatable {
    let id: UUID
    let role: Role
    var content: String
    let timestamp: Date
    var isStreaming: Bool

    enum Role: String, Codable {
        case user
        case assistant
        case system
        case tool
    }

    init(
        id: UUID = UUID(),
        role: Role,
        content: String,
        timestamp: Date = Date(),
        isStreaming: Bool = false
    ) {
        self.id = id
        self.role = role
        self.content = content
        self.timestamp = timestamp
        self.isStreaming = isStreaming
    }

    /// Creates a user message
    static func user(_ content: String) -> ChatMessage {
        ChatMessage(role: .user, content: content)
    }

    /// Creates an assistant message
    static func assistant(_ content: String, isStreaming: Bool = false) -> ChatMessage {
        ChatMessage(role: .assistant, content: content, isStreaming: isStreaming)
    }

    /// Creates a system message
    static func system(_ content: String) -> ChatMessage {
        ChatMessage(role: .system, content: content)
    }

    /// Creates a tool result message
    static func toolResult(_ content: String) -> ChatMessage {
        ChatMessage(role: .tool, content: content)
    }
}

// MARK: - Conversation History Management

extension Array where Element == ChatMessage {
    /// Returns the last N turns (user + assistant pairs)
    func lastTurns(_ n: Int) -> [ChatMessage] {
        let nonSystemMessages = self.filter { $0.role != .system }
        let turnCount = min(n * 2, nonSystemMessages.count)
        return Array(nonSystemMessages.suffix(turnCount))
    }

    /// Estimates token count (rough approximation: 4 chars = 1 token)
    var estimatedTokenCount: Int {
        self.reduce(0) { $0 + ($1.content.count / 4) }
    }

    /// Trims conversation to fit within token budget
    func trimmed(toTokenBudget budget: Int, keepSystemPrompt: Bool = true) -> [ChatMessage] {
        var result: [ChatMessage] = []
        var currentTokens = 0

        // Always keep system prompt if present
        if keepSystemPrompt, let systemMsg = self.first(where: { $0.role == .system }) {
            result.append(systemMsg)
            currentTokens += systemMsg.content.count / 4
        }

        // Add messages from most recent, respecting budget
        let nonSystemMessages = self.filter { $0.role != .system }
        for message in nonSystemMessages.reversed() {
            let messageTokens = message.content.count / 4
            if currentTokens + messageTokens <= budget {
                result.insert(message, at: keepSystemPrompt ? 1 : 0)
                currentTokens += messageTokens
            } else {
                break
            }
        }

        return result
    }
}

import Foundation

/// Builds prompts for the LLM including system prompt, conversation history, and tool descriptions
struct PromptBuilder {
    // MARK: - Properties

    private let systemPrompt: String
    private let tools: [any Tool]
    private let maxContextTokens: Int
    private let language: SupportedLanguage

    // MARK: - Initialization

    init(
        tools: [any Tool] = [],
        maxContextTokens: Int = 2048,
        language: SupportedLanguage = .german
    ) {
        self.tools = tools
        self.maxContextTokens = maxContextTokens
        self.language = language

        // Build system prompt based on language
        self.systemPrompt = Self.buildSystemPrompt(tools: tools, language: language)
    }

    // MARK: - Public Methods

    /// Build the complete prompt from conversation history
    func buildPrompt(from messages: [ChatMessage]) -> String {
        var prompt = ""

        // Add system prompt
        prompt += "<|system|>\n\(systemPrompt)\n"

        // Filter and trim messages to fit context
        let trimmedMessages = messages.trimmed(
            toTokenBudget: maxContextTokens - (systemPrompt.count / 4) - 200,
            keepSystemPrompt: false
        )

        // Add conversation history
        for message in trimmedMessages {
            switch message.role {
            case .user:
                prompt += "<|user|>\n\(message.content)\n"
            case .assistant:
                prompt += "<|assistant|>\n\(message.content)\n"
            case .tool:
                prompt += "<|tool_result|>\n\(message.content)\n"
            case .system:
                // System messages are already included
                break
            }
        }

        // Add assistant turn prefix for generation
        prompt += "<|assistant|>\n"

        return prompt
    }

    /// Build prompt with tool result injected
    func buildPromptWithToolResult(
        from messages: [ChatMessage],
        toolResult: String
    ) -> String {
        var messagesWithResult = messages
        messagesWithResult.append(.toolResult(toolResult))
        return buildPrompt(from: messagesWithResult)
    }

    // MARK: - System Prompt Templates

    private static func buildSystemPrompt(tools: [any Tool], language: SupportedLanguage) -> String {
        let basePrompt: String

        switch language {
        case .german:
            basePrompt = """
            Du bist ein hilfreicher Sprachassistent. Du läufst lokal auf dem Gerät des Nutzers.

            Wichtige Richtlinien:
            - Antworte präzise und auf den Punkt.
            - Halte deine Antworten kurz (1-3 Sätze), da sie vorgelesen werden.
            - Wenn du etwas nicht weißt, sage es ehrlich.
            - Sprich Deutsch, es sei denn, der Nutzer spricht Englisch.
            """
        case .english:
            basePrompt = """
            You are a helpful voice assistant. You run locally on the user's device.

            Important guidelines:
            - Be concise and to the point.
            - Keep responses short (1-3 sentences) as they will be spoken aloud.
            - If you don't know something, say so honestly.
            - Speak English unless the user speaks German.
            """
        }

        // Add tool descriptions if available
        var fullPrompt = basePrompt

        if !tools.isEmpty {
            let toolSection: String
            switch language {
            case .german:
                toolSection = """


                Du hast Zugang zu folgenden Tools für Recherche:
                \(tools.promptDescription)

                Verwende Tools nur wenn nötig. Für einfache Fragen antworte direkt.
                Nach einem Tool-Aufruf warte auf das Ergebnis und formuliere dann deine Antwort.
                """
            case .english:
                toolSection = """


                You have access to the following tools for research:
                \(tools.promptDescription)

                Only use tools when necessary. For simple questions, answer directly.
                After a tool call, wait for the result and then formulate your response.
                """
            }
            fullPrompt += toolSection
        }

        return fullPrompt
    }

    // MARK: - Alternative Prompt Formats

    /// Build prompt in ChatML format (for models trained on ChatML)
    func buildChatMLPrompt(from messages: [ChatMessage]) -> String {
        var prompt = "<|im_start|>system\n\(systemPrompt)<|im_end|>\n"

        let trimmedMessages = messages.trimmed(
            toTokenBudget: maxContextTokens - (systemPrompt.count / 4) - 200,
            keepSystemPrompt: false
        )

        for message in trimmedMessages {
            switch message.role {
            case .user:
                prompt += "<|im_start|>user\n\(message.content)<|im_end|>\n"
            case .assistant:
                prompt += "<|im_start|>assistant\n\(message.content)<|im_end|>\n"
            case .tool:
                prompt += "<|im_start|>tool\n\(message.content)<|im_end|>\n"
            case .system:
                break
            }
        }

        prompt += "<|im_start|>assistant\n"
        return prompt
    }

    /// Build prompt in Llama format
    func buildLlamaPrompt(from messages: [ChatMessage]) -> String {
        var prompt = "[INST] <<SYS>>\n\(systemPrompt)\n<</SYS>>\n\n"

        let trimmedMessages = messages.trimmed(
            toTokenBudget: maxContextTokens - (systemPrompt.count / 4) - 200,
            keepSystemPrompt: false
        )

        var isFirstUser = true
        for message in trimmedMessages {
            switch message.role {
            case .user:
                if isFirstUser {
                    prompt += "\(message.content) [/INST] "
                    isFirstUser = false
                } else {
                    prompt += "[INST] \(message.content) [/INST] "
                }
            case .assistant:
                prompt += "\(message.content) "
            case .tool:
                prompt += "[Tool Result: \(message.content)] "
            case .system:
                break
            }
        }

        return prompt
    }
}

// MARK: - Conversation Summarizer

/// Summarizes conversation history to save context space
struct ConversationSummarizer {
    /// Create a brief summary of older messages
    static func summarize(_ messages: [ChatMessage], maxLength: Int = 200) -> String {
        let nonSystemMessages = messages.filter { $0.role != .system }

        guard nonSystemMessages.count > 4 else {
            return "" // Not enough messages to summarize
        }

        // Take messages to summarize (all except last 4)
        let messagesToSummarize = Array(nonSystemMessages.dropLast(4))

        var summary = "Previous conversation summary: "
        var topics: [String] = []

        for message in messagesToSummarize {
            // Extract key topics (simple keyword extraction)
            let words = message.content
                .components(separatedBy: .whitespaces)
                .filter { $0.count > 4 }
                .prefix(3)

            topics.append(contentsOf: words)
        }

        // Remove duplicates and limit
        let uniqueTopics = Array(Set(topics)).prefix(5)
        summary += "Topics discussed: \(uniqueTopics.joined(separator: ", "))."

        if summary.count > maxLength {
            summary = String(summary.prefix(maxLength)) + "..."
        }

        return summary
    }
}

import Foundation
import Combine

/// Main ViewModel coordinating all assistant functionality
@MainActor
final class AssistantViewModel: ObservableObject {
    // MARK: - Published Properties

    @Published private(set) var state: AssistantState = .idle
    @Published private(set) var messages: [ChatMessage] = []
    @Published private(set) var currentTranscript: String = ""
    @Published private(set) var streamingResponse: String = ""
    @Published var selectedLanguage: SupportedLanguage = .german
    @Published var settings: AppSettings = AppSettings()

    @Published private(set) var isModelLoaded = false
    @Published private(set) var modelLoadingProgress: String = ""

    // MARK: - Services

    private let sttService: SpeechToTextService
    private let ttsService: TextToSpeechService
    private let llmService: LLMService
    private let toolRouter: ToolRouter

    private var promptBuilder: PromptBuilder

    // MARK: - Private Properties

    private var currentTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()

    // MARK: - Initialization

    init() {
        self.sttService = SpeechToTextService()
        self.ttsService = TextToSpeechService()
        self.llmService = LLMService()
        self.toolRouter = ToolRouter()

        // Register tools
        toolRouter.register(WikipediaSearchTool())

        // Initialize prompt builder with tools
        self.promptBuilder = PromptBuilder(
            tools: toolRouter.registeredTools,
            maxContextTokens: settings.llmConfig.contextSize,
            language: selectedLanguage
        )

        setupBindings()
    }

    // MARK: - Setup

    private func setupBindings() {
        // Sync transcript from STT service
        sttService.$transcript
            .receive(on: DispatchQueue.main)
            .assign(to: &$currentTranscript)

        // Sync model loaded state
        llmService.$isLoaded
            .receive(on: DispatchQueue.main)
            .assign(to: &$isModelLoaded)

        // Update services when language changes
        $selectedLanguage
            .sink { [weak self] language in
                self?.sttService.setLanguage(language)
                self?.ttsService.setLanguage(language)
                self?.updatePromptBuilder()
            }
            .store(in: &cancellables)
    }

    private func updatePromptBuilder() {
        promptBuilder = PromptBuilder(
            tools: settings.toolsEnabled ? toolRouter.registeredTools : [],
            maxContextTokens: settings.llmConfig.contextSize,
            language: selectedLanguage
        )
    }

    // MARK: - Model Loading

    /// Load the LLM model from the specified path
    func loadModel(from path: String) async {
        state = .thinking
        modelLoadingProgress = "Loading model..."

        do {
            try await llmService.initialize(modelPath: path)
            modelLoadingProgress = "Model loaded successfully"
            state = .idle
        } catch {
            state = .error(error.localizedDescription)
            modelLoadingProgress = "Failed to load model"
        }
    }

    /// Get the default model path in the app's documents directory
    var defaultModelPath: String {
        let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return documentsPath.appendingPathComponent("model.gguf").path
    }

    /// Check if a model file exists at the default path
    var modelFileExists: Bool {
        FileManager.default.fileExists(atPath: defaultModelPath)
    }

    // MARK: - Voice Interaction

    /// Start listening for speech input
    func startListening() async {
        guard state == .idle else { return }

        currentTask?.cancel()
        currentTask = Task {
            do {
                state = .listening
                try await sttService.startListening()

                // Wait until user stops (handled by stopListening)
            } catch {
                if !Task.isCancelled {
                    state = .error(error.localizedDescription)
                }
            }
        }
    }

    /// Stop listening and process the transcript
    func stopListening() async {
        guard state == .listening else { return }

        await sttService.stopListening()
        let transcript = sttService.finalizeAndReset()

        guard !transcript.isEmpty else {
            state = .idle
            return
        }

        // Add user message
        let userMessage = ChatMessage.user(transcript)
        messages.append(userMessage)

        // Generate response
        await generateResponse()
    }

    /// Cancel all ongoing operations
    func cancel() {
        currentTask?.cancel()
        currentTask = nil

        Task {
            await sttService.stopListening()
        }

        ttsService.stop()
        llmService.cancel()

        streamingResponse = ""
        state = .idle
    }

    // MARK: - Response Generation

    private func generateResponse() async {
        guard isModelLoaded else {
            let errorMessage = selectedLanguage == .german ?
                "Modell nicht geladen. Bitte laden Sie zuerst ein Modell." :
                "Model not loaded. Please load a model first."
            messages.append(.assistant(errorMessage))
            state = .idle
            return
        }

        state = .thinking
        streamingResponse = ""

        // Create placeholder message for streaming
        let assistantMessage = ChatMessage.assistant("", isStreaming: true)
        messages.append(assistantMessage)
        let messageIndex = messages.count - 1

        do {
            // Build prompt
            let prompt = promptBuilder.buildPrompt(from: messages.dropLast())

            // Generate with streaming
            let response = try await llmService.generate(prompt: prompt) { [weak self] token in
                guard let self = self else { return }
                self.streamingResponse += token
                self.messages[messageIndex].content = self.streamingResponse
            }

            // Check for tool call
            if ToolCallParser.containsToolCall(response) {
                await handleToolCall(response: response, messageIndex: messageIndex)
            } else {
                // Finalize message
                messages[messageIndex].content = response
                messages[messageIndex].isStreaming = false

                // Speak the response
                if settings.autoSpeak {
                    await speakResponse(response)
                } else {
                    state = .idle
                }
            }
        } catch {
            if error is CancellationError || (error as? LLMError) == .cancelled {
                // Cancelled by user - remove incomplete message
                if messages[messageIndex].content.isEmpty {
                    messages.remove(at: messageIndex)
                }
            } else {
                messages[messageIndex].content = "Error: \(error.localizedDescription)"
                messages[messageIndex].isStreaming = false
            }
            state = .idle
        }

        streamingResponse = ""
    }

    // MARK: - Tool Handling

    private func handleToolCall(response: String, messageIndex: Int) async {
        // Extract non-tool-call part of response
        let cleanResponse = ToolCallParser.removeToolCall(from: response)
        messages[messageIndex].content = cleanResponse
        messages[messageIndex].isStreaming = false

        // Execute tool
        guard let toolResult = await toolRouter.processAndExecute(response) else {
            return
        }

        // Add tool result to context
        let formattedResult = ToolRouter.formatResultForContext(toolResult)
        messages.append(.toolResult(formattedResult))

        // Generate follow-up response with tool result
        state = .thinking
        streamingResponse = ""

        let followUpMessage = ChatMessage.assistant("", isStreaming: true)
        messages.append(followUpMessage)
        let followUpIndex = messages.count - 1

        do {
            let prompt = promptBuilder.buildPrompt(from: messages.dropLast())

            let followUpResponse = try await llmService.generate(prompt: prompt) { [weak self] token in
                guard let self = self else { return }
                self.streamingResponse += token
                self.messages[followUpIndex].content = self.streamingResponse
            }

            messages[followUpIndex].content = followUpResponse
            messages[followUpIndex].isStreaming = false

            if settings.autoSpeak {
                await speakResponse(followUpResponse)
            } else {
                state = .idle
            }
        } catch {
            messages[followUpIndex].content = "Error processing tool result: \(error.localizedDescription)"
            messages[followUpIndex].isStreaming = false
            state = .idle
        }

        streamingResponse = ""
    }

    // MARK: - Text-to-Speech

    private func speakResponse(_ text: String) async {
        // Clean text for speaking (remove tool-related tags, etc.)
        let cleanText = cleanTextForSpeech(text)

        guard !cleanText.isEmpty else {
            state = .idle
            return
        }

        state = .speaking
        await ttsService.speak(cleanText, language: selectedLanguage)
        state = .idle
    }

    private func cleanTextForSpeech(_ text: String) -> String {
        var cleaned = text

        // Remove markdown formatting
        cleaned = cleaned.replacingOccurrences(of: "**", with: "")
        cleaned = cleaned.replacingOccurrences(of: "*", with: "")
        cleaned = cleaned.replacingOccurrences(of: "`", with: "")

        // Remove URLs
        if let urlRegex = try? NSRegularExpression(pattern: "https?://\\S+", options: []) {
            let range = NSRange(cleaned.startIndex..., in: cleaned)
            cleaned = urlRegex.stringByReplacingMatches(in: cleaned, options: [], range: range, withTemplate: "")
        }

        // Remove tool tags
        cleaned = cleaned.replacingOccurrences(of: "<tool_call>", with: "")
        cleaned = cleaned.replacingOccurrences(of: "</tool_call>", with: "")

        // Remove excessive whitespace
        cleaned = cleaned.components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")

        return cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Conversation Management

    /// Clear all messages
    func clearConversation() {
        messages.removeAll()
        streamingResponse = ""
    }

    /// Remove the last message pair (user + assistant)
    func undoLastExchange() {
        guard messages.count >= 2 else { return }

        // Remove messages until we've removed one user message
        while !messages.isEmpty {
            let removed = messages.removeLast()
            if removed.role == .user {
                break
            }
        }
    }

    // MARK: - Permission Handling

    /// Request all necessary permissions
    func requestPermissions() async -> Bool {
        await sttService.requestAuthorization()
    }

    /// Check if all permissions are granted
    var hasAllPermissions: Bool {
        sttService.authorizationStatus == .authorized
    }
}

// MARK: - Preview Helper

#if DEBUG
extension AssistantViewModel {
    static var preview: AssistantViewModel {
        let vm = AssistantViewModel()
        vm.messages = [
            .user("Hallo, wie geht es dir?"),
            .assistant("Hallo! Mir geht es gut, danke der Nachfrage. Wie kann ich Ihnen heute helfen?"),
            .user("Was ist die Hauptstadt von Deutschland?"),
            .assistant("Die Hauptstadt von Deutschland ist Berlin.")
        ]
        return vm
    }
}
#endif

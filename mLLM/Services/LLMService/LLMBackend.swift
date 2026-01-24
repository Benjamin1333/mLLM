import Foundation

/// Protocol defining the interface for LLM backends
/// This abstraction allows swapping between different inference engines
/// (e.g., llama.cpp, MLX, Core ML) without changing the rest of the app
protocol LLMBackend: AnyObject {
    /// Whether the model is currently loaded and ready
    var isLoaded: Bool { get }

    /// The name of this backend for logging/UI purposes
    var backendName: String { get }

    /// Load a model from the specified path
    /// - Parameter path: Path to the model file (e.g., .gguf for llama.cpp)
    /// - Parameter config: Configuration for the model
    func loadModel(from path: String, config: LLMConfiguration) async throws

    /// Unload the model and free memory
    func unloadModel()

    /// Generate a completion for the given prompt
    /// - Parameter prompt: The full prompt including system message and conversation
    /// - Parameter onToken: Callback for each generated token (for streaming)
    /// - Returns: The complete generated response
    func generate(
        prompt: String,
        maxTokens: Int,
        temperature: Float,
        onToken: @escaping (String) -> Void
    ) async throws -> String

    /// Cancel any ongoing generation
    func cancelGeneration()
}

// MARK: - LLM Errors

enum LLMError: LocalizedError {
    case modelNotLoaded
    case modelLoadFailed(String)
    case generationFailed(String)
    case cancelled
    case outOfMemory
    case invalidModelFormat
    case backendNotAvailable(String)

    var errorDescription: String? {
        switch self {
        case .modelNotLoaded:
            return "Model is not loaded. Please load a model first."
        case .modelLoadFailed(let reason):
            return "Failed to load model: \(reason)"
        case .generationFailed(let reason):
            return "Generation failed: \(reason)"
        case .cancelled:
            return "Generation was cancelled."
        case .outOfMemory:
            return "Out of memory. Try a smaller model or reduce context size."
        case .invalidModelFormat:
            return "Invalid model format. Please use a compatible model file."
        case .backendNotAvailable(let backend):
            return "\(backend) backend is not available on this device."
        }
    }
}

// MARK: - LLM Service (Facade)

/// Main service that manages LLM backends and provides a unified interface
@MainActor
final class LLMService: ObservableObject {
    @Published private(set) var isLoaded = false
    @Published private(set) var isGenerating = false
    @Published private(set) var currentBackend: String = "None"

    private var backend: LLMBackend?
    private var config: LLMConfiguration

    init(config: LLMConfiguration = .default) {
        self.config = config
    }

    /// Initialize with the best available backend
    func initialize(modelPath: String) async throws {
        // Try backends in order of preference
        // 1. MLX (if available on iOS - currently experimental)
        // 2. llama.cpp (primary fallback, well-tested on iOS)

        #if canImport(MLX)
        // MLX is primarily macOS - check if iOS support is available
        let mlxBackend = MLXBackend()
        if mlxBackend.isAvailable {
            backend = mlxBackend
            currentBackend = "MLX"
        }
        #endif

        // Fallback to llama.cpp (primary for iOS)
        if backend == nil {
            backend = LlamaCppBackend()
            currentBackend = "llama.cpp"
        }

        try await backend?.loadModel(from: modelPath, config: config)
        isLoaded = backend?.isLoaded ?? false
    }

    /// Generate response with streaming
    func generate(
        prompt: String,
        onToken: @escaping (String) -> Void
    ) async throws -> String {
        guard let backend = backend, backend.isLoaded else {
            throw LLMError.modelNotLoaded
        }

        isGenerating = true
        defer { isGenerating = false }

        return try await backend.generate(
            prompt: prompt,
            maxTokens: config.maxTokens,
            temperature: config.temperature,
            onToken: onToken
        )
    }

    /// Cancel ongoing generation
    func cancel() {
        backend?.cancelGeneration()
        isGenerating = false
    }

    /// Unload model to free memory
    func unload() {
        backend?.unloadModel()
        isLoaded = false
    }

    /// Update configuration
    func updateConfig(_ newConfig: LLMConfiguration) {
        self.config = newConfig
    }
}

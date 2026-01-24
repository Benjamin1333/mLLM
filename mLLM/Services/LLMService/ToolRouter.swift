import Foundation

/// Routes and executes tool calls from LLM output
@MainActor
final class ToolRouter: ObservableObject {
    // MARK: - Published Properties

    @Published private(set) var isExecuting = false
    @Published private(set) var lastResult: ToolResult?

    // MARK: - Properties

    private var tools: [String: any Tool] = [:]
    private let timeout: TimeInterval
    private let maxCallsPerTurn: Int

    // MARK: - Initialization

    init(timeout: TimeInterval = 15.0, maxCallsPerTurn: Int = 1) {
        self.timeout = timeout
        self.maxCallsPerTurn = maxCallsPerTurn
    }

    // MARK: - Tool Registration

    /// Register a tool
    func register(_ tool: any Tool) {
        tools[tool.name] = tool
    }

    /// Register multiple tools
    func register(_ newTools: [any Tool]) {
        for tool in newTools {
            register(tool)
        }
    }

    /// Unregister a tool
    func unregister(named name: String) {
        tools.removeValue(forKey: name)
    }

    /// Get all registered tools
    var registeredTools: [any Tool] {
        Array(tools.values)
    }

    // MARK: - Tool Execution

    /// Check if text contains a tool call and execute it
    /// - Parameter text: The LLM output text to check
    /// - Returns: Tool result if a tool was called, nil otherwise
    func processAndExecute(_ text: String) async -> ToolResult? {
        guard ToolCallParser.containsToolCall(text) else {
            return nil
        }

        guard let toolCall = ToolCallParser.parse(text) else {
            return ToolResult(
                toolName: "unknown",
                success: false,
                output: "Failed to parse tool call from response.",
                executionTime: 0
            )
        }

        return await execute(toolCall)
    }

    /// Execute a specific tool call
    func execute(_ toolCall: ToolCall) async -> ToolResult {
        let startTime = Date()
        isExecuting = true

        defer {
            isExecuting = false
        }

        // Find the tool
        guard let tool = tools[toolCall.name] else {
            let result = ToolResult(
                toolName: toolCall.name,
                success: false,
                output: "Tool '\(toolCall.name)' is not available.",
                executionTime: Date().timeIntervalSince(startTime)
            )
            lastResult = result
            return result
        }

        // Execute with timeout
        do {
            let output = try await withTimeout(seconds: timeout) {
                try await tool.run(args: toolCall.args)
            }

            let result = ToolResult(
                toolName: toolCall.name,
                success: true,
                output: output,
                executionTime: Date().timeIntervalSince(startTime)
            )
            lastResult = result
            return result
        } catch is TimeoutError {
            let result = ToolResult(
                toolName: toolCall.name,
                success: false,
                output: "Tool execution timed out after \(Int(timeout)) seconds.",
                executionTime: timeout
            )
            lastResult = result
            return result
        } catch let error as ToolError {
            let result = ToolResult(
                toolName: toolCall.name,
                success: false,
                output: error.localizedDescription,
                executionTime: Date().timeIntervalSince(startTime)
            )
            lastResult = result
            return result
        } catch {
            let result = ToolResult(
                toolName: toolCall.name,
                success: false,
                output: "Unexpected error: \(error.localizedDescription)",
                executionTime: Date().timeIntervalSince(startTime)
            )
            lastResult = result
            return result
        }
    }

    // MARK: - Helper Methods

    /// Execute with timeout
    private func withTimeout<T>(seconds: TimeInterval, operation: @escaping () async throws -> T) async throws -> T {
        try await withThrowingTaskGroup(of: T.self) { group in
            group.addTask {
                try await operation()
            }

            group.addTask {
                try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
                throw TimeoutError()
            }

            guard let result = try await group.next() else {
                throw TimeoutError()
            }

            group.cancelAll()
            return result
        }
    }
}

// MARK: - Timeout Error

struct TimeoutError: Error {}

// MARK: - Tool Response Formatter

extension ToolRouter {
    /// Format tool result for injection back into conversation
    static func formatResultForContext(_ result: ToolResult) -> String {
        if result.success {
            return """
            [Tool Result - \(result.toolName)]
            \(result.output)
            [End Tool Result]
            """
        } else {
            return """
            [Tool Error - \(result.toolName)]
            \(result.output)
            [End Tool Error]
            """
        }
    }

    /// Format tool result for user display (less verbose)
    static func formatResultForDisplay(_ result: ToolResult) -> String {
        if result.success {
            return "📚 \(result.output)"
        } else {
            return "⚠️ \(result.output)"
        }
    }
}

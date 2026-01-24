import Foundation

/// Protocol defining a tool that the LLM can use
protocol Tool {
    /// Unique identifier for the tool
    var name: String { get }

    /// Human-readable description of what the tool does
    var description: String { get }

    /// JSON schema describing the expected arguments
    var argsSchema: String { get }

    /// Whether this tool requires network access
    var requiresNetwork: Bool { get }

    /// Execute the tool with the given arguments
    /// - Parameter args: Dictionary of argument names to values
    /// - Returns: The result of the tool execution
    func run(args: [String: Any]) async throws -> String
}

// MARK: - Tool Errors

enum ToolError: LocalizedError {
    case invalidArguments(String)
    case networkUnavailable
    case executionFailed(String)
    case timeout
    case toolNotFound(String)
    case parseError(String)

    var errorDescription: String? {
        switch self {
        case .invalidArguments(let message):
            return "Invalid arguments: \(message)"
        case .networkUnavailable:
            return "Network is unavailable. This tool requires an internet connection."
        case .executionFailed(let message):
            return "Tool execution failed: \(message)"
        case .timeout:
            return "Tool execution timed out."
        case .toolNotFound(let name):
            return "Tool '\(name)' not found."
        case .parseError(let message):
            return "Failed to parse tool call: \(message)"
        }
    }
}

// MARK: - Tool Call Models

/// Represents a parsed tool call from the LLM output
struct ToolCall: Equatable {
    let name: String
    let args: [String: Any]

    static func == (lhs: ToolCall, rhs: ToolCall) -> Bool {
        lhs.name == rhs.name
        // Note: args comparison is simplified; deep equality would require more work
    }
}

/// Result of a tool execution
struct ToolResult {
    let toolName: String
    let success: Bool
    let output: String
    let executionTime: TimeInterval
}

// MARK: - Tool Call Parser

/// Parses tool calls from LLM output
struct ToolCallParser {
    /// Pattern for tool calls: <tool_call>{"name":"...", "args":{...}}</tool_call>
    private static let toolCallPattern = #"<tool_call>\s*(\{[^}]+\})\s*</tool_call>"#

    /// Parse a single tool call from text
    static func parse(_ text: String) -> ToolCall? {
        guard let regex = try? NSRegularExpression(pattern: toolCallPattern, options: [.dotMatchesLineSeparators]) else {
            return nil
        }

        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, options: [], range: range) else {
            return nil
        }

        guard let jsonRange = Range(match.range(at: 1), in: text) else {
            return nil
        }

        let jsonString = String(text[jsonRange])

        guard let data = jsonString.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let name = json["name"] as? String else {
            return nil
        }

        let args = json["args"] as? [String: Any] ?? [:]
        return ToolCall(name: name, args: args)
    }

    /// Check if text contains a tool call
    static func containsToolCall(_ text: String) -> Bool {
        text.contains("<tool_call>") && text.contains("</tool_call>")
    }

    /// Remove tool call from text, returning the clean text
    static func removeToolCall(from text: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: toolCallPattern, options: [.dotMatchesLineSeparators]) else {
            return text
        }

        let range = NSRange(text.startIndex..., in: text)
        return regex.stringByReplacingMatches(in: text, options: [], range: range, withTemplate: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - Tool Descriptions for Prompt

extension Array where Element == any Tool {
    /// Generate tool descriptions for the system prompt
    var promptDescription: String {
        if isEmpty {
            return "No tools available."
        }

        var description = "Available tools:\n"
        for tool in self {
            description += """

            - \(tool.name): \(tool.description)
              Arguments: \(tool.argsSchema)
              Network required: \(tool.requiresNetwork ? "Yes" : "No")

            """
        }

        description += """

        To use a tool, include in your response:
        <tool_call>{"name":"tool_name","args":{"arg1":"value1"}}</tool_call>

        Only use one tool per response. Wait for the result before continuing.
        """

        return description
    }
}

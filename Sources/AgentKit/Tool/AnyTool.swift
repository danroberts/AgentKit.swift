import Foundation

/// A type-erased wrapper around any `Tool`.
///
/// Because `Tool` has associated types, it cannot be stored heterogeneously.
/// `AnyTool` wraps any tool with JSON serialization at the boundary,
/// matching how LLM APIs exchange tool arguments and results.
public struct AnyTool: Sendable {
    /// The tool definition (name, description, input schema) sent to the LLM.
    public let definition: ToolDefinition

    /// Execute the tool with raw JSON input, returning raw JSON output.
    private let _execute: @Sendable (Data, ToolContext) async throws -> Data

    /// Create a type-erased wrapper from a concrete Tool.
    public init<T: Tool>(_ tool: T, inputSchema: JSONSchema) {
        self.definition = ToolDefinition(
            name: T.name,
            description: T.description,
            inputSchema: inputSchema
        )
        self._execute = { data, context in
            let input = try JSONDecoder().decode(T.Input.self, from: data)
            let output = try await tool.call(input)
            return try JSONEncoder().encode(output)
        }
    }

    /// Execute with raw JSON data.
    public func execute(inputJSON: Data, context: ToolContext) async throws -> Data {
        try await _execute(inputJSON, context)
    }

    /// Execute with a JSON string, returning a JSON string.
    public func execute(inputJSONString: String, context: ToolContext) async throws -> String {
        guard let data = inputJSONString.data(using: .utf8) else {
            throw AgentError.toolExecutionFailed(
                toolName: definition.name,
                underlying: ToolExecutionError.invalidInput("Invalid UTF-8 in tool input JSON")
            )
        }
        let result = try await execute(inputJSON: data, context: context)
        return String(data: result, encoding: .utf8) ?? "{}"
    }
}

enum ToolExecutionError: Error, Sendable {
    case invalidInput(String)
}

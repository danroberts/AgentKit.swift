import AgentKit
import Foundation

/// A configurable mock tool for testing.
///
/// Usage:
/// ```swift
/// let mockTool = MockTool<SearchInput, SearchOutput>(
///     name: "search",
///     description: "Search for items"
/// ) { input in
///     SearchOutput(results: ["result1", "result2"])
/// }
/// ```
public struct MockTool<I: ToolInput, O: ToolOutput>: Tool {
    public typealias Input = I
    public typealias Output = O

    public static var name: String { _name }
    public static var description: String { _description }

    // Static property workaround
    private static var _name: String { "mock_tool" }
    private static var _description: String { "A mock tool" }

    private let _toolName: String
    private let _toolDescription: String
    private let handler: @Sendable (I) async throws -> O

    public init(
        name: String,
        description: String,
        handler: @escaping @Sendable (I) async throws -> O
    ) {
        self._toolName = name
        self._toolDescription = description
        self.handler = handler
    }

    public func call(_ input: I) async throws -> O {
        try await handler(input)
    }
}

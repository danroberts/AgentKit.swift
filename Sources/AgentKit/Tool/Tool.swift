import Foundation

/// Marker protocol for tool input types.
/// Conforming types are automatically converted to JSON Schema for the LLM.
public protocol ToolInput: Codable, Sendable {}

/// Marker protocol for tool output types.
public protocol ToolOutput: Codable, Sendable {}

/// A typed tool that an agent can invoke.
///
/// Example:
/// ```swift
/// struct FetchNewsTool: Tool {
///     static let name = "fetch_news"
///     static let description = "Fetch top news headlines"
///
///     struct Input: ToolInput { let category: String?; let count: Int? }
///     struct Output: ToolOutput { let articles: [Article] }
///
///     func call(_ input: Input) async throws -> Output {
///         // implementation
///     }
/// }
/// ```
public protocol Tool: Sendable {
    associatedtype Input: ToolInput
    associatedtype Output: ToolOutput

    /// The tool name as presented to the LLM.
    static var name: String { get }

    /// A description of what this tool does, used by the LLM to decide when to call it.
    static var description: String { get }

    /// Execute the tool with the given input.
    func call(_ input: Input) async throws -> Output
}

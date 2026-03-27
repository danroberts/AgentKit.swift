/// A collection of type-erased tools available to an agent.
///
/// Use the result builder syntax:
/// ```swift
/// let tools = ToolSet {
///     AppleMusicSearchTool()
///     FetchNewsTool()
/// }
/// ```
public struct ToolSet: Sendable {
    /// An empty tool set.
    public static let empty = ToolSet(tools: [])

    /// The type-erased tools.
    public let tools: [AnyTool]

    /// The tool definitions, suitable for sending to an LLM.
    public var definitions: [ToolDefinition] {
        tools.map(\.definition)
    }

    /// Look up a tool by name.
    public func tool(named name: String) -> AnyTool? {
        tools.first { $0.definition.name == name }
    }

    public init(tools: [AnyTool]) {
        self.tools = tools
    }

    public init(@ToolSetBuilder _ build: () -> [AnyTool]) {
        self.tools = build()
    }
}

/// Result builder for constructing a `ToolSet`.
@resultBuilder
public struct ToolSetBuilder {
    public static func buildBlock(_ components: AnyTool...) -> [AnyTool] {
        components
    }

    public static func buildOptional(_ component: [AnyTool]?) -> [AnyTool] {
        component ?? []
    }

    public static func buildEither(first component: [AnyTool]) -> [AnyTool] {
        component
    }

    public static func buildEither(second component: [AnyTool]) -> [AnyTool] {
        component
    }

    public static func buildArray(_ components: [[AnyTool]]) -> [AnyTool] {
        components.flatMap { $0 }
    }
}

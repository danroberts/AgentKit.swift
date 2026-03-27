import Foundation

/// The core protocol for defining an agent.
///
/// An agent declares its identity, LLM preferences, tools, and prompt-building logic.
/// The `AgentRunner` handles execution — the agentic loop of calling the LLM,
/// executing tools, and iterating until a final output.
///
/// Example:
/// ```swift
/// struct MusicResearcherAgent: Agent {
///     static let id = "music_researcher"
///     static let displayName = "Music Researcher"
///     let model: ModelPreference = .cheapest
///     let tools = ToolSet { AppleMusicSearchTool() }
///     let systemPrompt = "You are a music researcher..."
///
///     func buildPrompt(context: AgentContext) async throws -> String {
///         "Find 5 new recommendations."
///     }
/// }
/// ```
public protocol Agent: Sendable {
    /// Unique identifier for this agent type.
    static var id: String { get }

    /// Human-readable display name.
    static var displayName: String { get }

    /// The agent's preference for model quality/cost tradeoff.
    var model: ModelPreference { get }

    /// How the agent's requests should be dispatched.
    var executionPolicy: ExecutionPolicy { get }

    /// The tools available to this agent.
    var tools: ToolSet { get }

    /// The system prompt defining the agent's role and behavior.
    var systemPrompt: String { get }

    /// Prompt caching configuration.
    var cachePolicy: CachePolicy { get }

    /// Memory retrieval configuration, if the agent uses memory.
    var memory: MemoryConfig? { get }

    /// Condition that must be met for this agent to run.
    var runCondition: RunCondition { get }

    /// Build the user prompt for a given execution context.
    /// Called by the runner at the start of each execution cycle.
    func buildPrompt(context: AgentContext) async throws -> String
}

// MARK: - Default Implementations

extension Agent {
    public var executionPolicy: ExecutionPolicy { .immediate }
    public var cachePolicy: CachePolicy { .none }
    public var memory: MemoryConfig? { nil }
    public var runCondition: RunCondition { .always }
    public var tools: ToolSet { .empty }
}

/// An agent that produces typed output.
///
/// When the LLM returns a final response, the runner parses it into the
/// associated `Output` type and calls `process(output:context:)`.
public protocol TypedAgent: Agent {
    associatedtype Output: Codable & Sendable

    /// Process the typed output from the LLM.
    func process(output: Output, context: AgentContext) async throws
}

/// An agent that produces an array of typed outputs.
///
/// Useful for agents that return multiple items (e.g., a list of recommendations).
public protocol BatchTypedAgent: Agent {
    associatedtype OutputElement: Codable & Sendable

    /// Process the array of typed outputs from the LLM.
    func process(output: [OutputElement], context: AgentContext) async throws
}

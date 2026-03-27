import os.log
import os.signpost

/// Signpost intervals for Instruments profiling of agent operations.
///
/// Provides intervals for:
/// - Agent run (full execution)
/// - LLM call (single completion request)
/// - Tool execution (single tool call)
public struct AgentSignposts: Sendable {
    private static let log = OSLog(
        subsystem: AgentLogger.subsystem,
        category: .pointsOfInterest
    )

    private static let agentRunLog = OSLog(
        subsystem: AgentLogger.subsystem,
        category: "AgentRun"
    )

    private static let llmCallLog = OSLog(
        subsystem: AgentLogger.subsystem,
        category: "LLMCall"
    )

    private static let toolExecutionLog = OSLog(
        subsystem: AgentLogger.subsystem,
        category: "ToolExecution"
    )

    /// Begin an agent run signpost interval.
    public static func beginAgentRun(agentID: String) -> OSSignpostID {
        let id = OSSignpostID(log: agentRunLog)
        os_signpost(.begin, log: agentRunLog, name: "AgentRun", signpostID: id, "%{public}s", agentID)
        return id
    }

    /// End an agent run signpost interval.
    public static func endAgentRun(id: OSSignpostID, agentID: String, steps: Int) {
        os_signpost(.end, log: agentRunLog, name: "AgentRun", signpostID: id, "%{public}s steps=%d", agentID, steps)
    }

    /// Begin an LLM call signpost interval.
    public static func beginLLMCall(model: String) -> OSSignpostID {
        let id = OSSignpostID(log: llmCallLog)
        os_signpost(.begin, log: llmCallLog, name: "LLMCall", signpostID: id, "%{public}s", model)
        return id
    }

    /// End an LLM call signpost interval.
    public static func endLLMCall(id: OSSignpostID, tokens: Int) {
        os_signpost(.end, log: llmCallLog, name: "LLMCall", signpostID: id, "tokens=%d", tokens)
    }

    /// Begin a tool execution signpost interval.
    public static func beginToolExecution(toolName: String) -> OSSignpostID {
        let id = OSSignpostID(log: toolExecutionLog)
        os_signpost(.begin, log: toolExecutionLog, name: "ToolExecution", signpostID: id, "%{public}s", toolName)
        return id
    }

    /// End a tool execution signpost interval.
    public static func endToolExecution(id: OSSignpostID, toolName: String) {
        os_signpost(.end, log: toolExecutionLog, name: "ToolExecution", signpostID: id, "%{public}s", toolName)
    }
}

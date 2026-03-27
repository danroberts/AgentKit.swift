import Foundation

/// Executes an agent's agentic loop: prompt → LLM call → tool execution → repeat.
///
/// The runner is the engine that drives agent execution. It handles:
/// - Building the initial conversation from the agent's system prompt and user prompt
/// - Calling the LLM provider
/// - Executing tool calls and feeding results back
/// - Accumulating metrics per step
/// - Cooperative cancellation
/// - Maximum iteration guards
///
/// Usage:
/// ```swift
/// let runner = AgentRunner(maxIterations: 10)
/// let result = try await runner.run(agent: myAgent, context: context)
/// ```
public struct AgentRunner: Sendable {
    public let maxIterations: Int

    public init(maxIterations: Int = 10) {
        self.maxIterations = maxIterations
    }

    /// Run an agent to completion.
    public func run(agent: some Agent, context: AgentContext) async throws -> AgentResult {
        let userPrompt = try await agent.buildPrompt(context: context)

        var conversation = Conversation(systemPrompt: agent.systemPrompt)
        conversation.appendUser(userPrompt)

        let toolExecutor = ToolExecutor(toolSet: agent.tools)
        let model = resolveModel(agent.model)

        for step in 0..<maxIterations {
            try Task.checkCancellation()

            let stepStart = Date()

            let request = CompletionRequest(
                conversation: conversation,
                model: model,
                tools: agent.tools.definitions,
                cachePolicy: agent.cachePolicy
            )

            let response = try await context.provider.complete(request)

            let stepMetrics = StepMetrics(
                stepIndex: step,
                tokenUsage: response.usage,
                latency: Date().timeIntervalSince(stepStart),
                model: response.model,
                toolCalls: extractToolCallNames(from: response.message),
                timestamp: Date()
            )
            await context.recordStep(stepMetrics)

            conversation.append(response.message)

            switch response.finishReason {
            case .stop, .maxTokens, .contentFilter:
                // Final output — try typed processing if applicable
                await processTypedOutput(agent: agent, message: response.message, context: context)
                let metrics = await context.metrics
                return .finalOutput(response.message, metrics)

            case .toolUse:
                let toolCalls = extractToolCalls(from: response.message)
                guard !toolCalls.isEmpty else {
                    let metrics = await context.metrics
                    return .finalOutput(response.message, metrics)
                }

                let toolContext = ToolContext(agentID: type(of: agent).id)
                let toolResults = try await toolExecutor.execute(
                    toolCalls: toolCalls,
                    context: toolContext
                )
                for result in toolResults {
                    conversation.append(result)
                }
            }
        }

        throw AgentError.maxIterationsExceeded(maxIterations)
    }

    // MARK: - Helpers

    private func resolveModel(_ preference: ModelPreference) -> ModelID {
        switch preference {
        case .specific(let id): return id
        case .cheapest: return .claude4Haiku
        case .balanced: return .claude4Haiku
        case .creative: return .claude4Sonnet
        case .best: return .claude4Opus
        }
    }

    private func extractToolCalls(from message: Message) -> [ToolUseContent] {
        message.content.compactMap {
            if case .toolUse(let tc) = $0 { return tc }
            return nil
        }
    }

    private func extractToolCallNames(from message: Message) -> [String] {
        extractToolCalls(from: message).map(\.name)
    }

    private func processTypedOutput(agent: some Agent, message: Message, context: AgentContext) async {
        // Typed output processing is handled at the protocol level.
        // Concrete implementations use TypedAgent or BatchTypedAgent
        // which requires the caller to handle the specific output type.
        // This base runner just returns the raw message.
    }
}

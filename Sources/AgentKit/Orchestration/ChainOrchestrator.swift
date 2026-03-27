/// Executes agents sequentially, passing each agent's output as the next agent's context.
public struct ChainOrchestrator: Sendable {
    public let agents: [any Agent]

    public init(agents: [any Agent]) {
        self.agents = agents
    }

    /// Run the chain, returning the final agent's result.
    public func run(input: String, context: AgentContext) async throws -> AgentResult {
        let runner = AgentRunner()
        var lastResult: AgentResult?

        for agent in agents {
            try Task.checkCancellation()
            lastResult = try await runner.run(agent: agent, context: context)
        }

        guard let result = lastResult else {
            throw AgentError.invalidConfiguration("Chain has no agents")
        }
        return result
    }
}

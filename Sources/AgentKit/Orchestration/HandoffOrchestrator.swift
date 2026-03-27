/// Manages agent handoffs — when one agent delegates to another.
public struct HandoffOrchestrator: Sendable {
    public let agents: [String: any Agent]
    public let entryAgentID: String
    public let maxHandoffs: Int

    public init(agents: [any Agent], entryAgentID: String, maxHandoffs: Int = 10) {
        self.agents = Dictionary(uniqueKeysWithValues: agents.map { (type(of: $0).id, $0) })
        self.entryAgentID = entryAgentID
        self.maxHandoffs = maxHandoffs
    }

    /// Run starting from the entry agent, following handoffs until final output.
    public func run(input: String, context: AgentContext) async throws -> AgentResult {
        let runner = AgentRunner()
        var currentAgentID = entryAgentID

        for _ in 0..<maxHandoffs {
            try Task.checkCancellation()

            guard let agent = agents[currentAgentID] else {
                throw AgentError.handoffFailed(targetAgentID: currentAgentID, reason: "Agent not found")
            }

            let result = try await runner.run(agent: agent, context: context)

            switch result {
            case .finalOutput, .requiresInput:
                return result
            case .handoff(let request):
                currentAgentID = request.targetAgentID
            }
        }

        throw AgentError.maxIterationsExceeded(maxHandoffs)
    }
}

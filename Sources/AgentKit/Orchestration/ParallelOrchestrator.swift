/// Executes multiple agents in parallel with optional concurrency limiting.
public struct ParallelOrchestrator: Sendable {
    public let agents: [any Agent]
    public let maxConcurrency: Int

    public init(agents: [any Agent], maxConcurrency: Int? = nil) {
        self.agents = agents
        self.maxConcurrency = maxConcurrency ?? agents.count
    }

    /// Run all agents in parallel, returning all results.
    public func run(input: String, context: AgentContext) async throws -> [AgentResult] {
        let runner = AgentRunner()
        let semaphore = AsyncSemaphore(limit: maxConcurrency)

        return try await withThrowingTaskGroup(of: (Int, AgentResult).self) { group in
            for (index, agent) in agents.enumerated() {
                group.addTask {
                    await semaphore.wait()
                    defer { Task { await semaphore.signal() } }
                    let result = try await runner.run(agent: agent, context: context)
                    return (index, result)
                }
            }

            var results: [(Int, AgentResult)] = []
            for try await result in group {
                results.append(result)
            }

            return results.sorted { $0.0 < $1.0 }.map(\.1)
        }
    }
}

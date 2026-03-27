/// Runs a generate-evaluate-refine loop between two agents.
public struct RefinementOrchestrator: Sendable {
    public let generator: any Agent
    public let evaluator: any Agent
    public let maxRefinements: Int

    public init(generator: any Agent, evaluator: any Agent, maxRefinements: Int = 3) {
        self.generator = generator
        self.evaluator = evaluator
        self.maxRefinements = maxRefinements
    }

    /// Run the refinement loop until the evaluator is satisfied or max refinements reached.
    public func run(input: String, context: AgentContext) async throws -> AgentResult {
        let runner = AgentRunner()

        for _ in 0..<maxRefinements {
            try Task.checkCancellation()

            // Generate
            let genResult = try await runner.run(agent: generator, context: context)

            // Evaluate
            let evalResult = try await runner.run(agent: evaluator, context: context)

            // If evaluator returns a final output (approval), we're done
            if case .finalOutput = evalResult {
                return genResult
            }
        }

        // Return the last generation result after max refinements
        return try await runner.run(agent: generator, context: context)
    }
}

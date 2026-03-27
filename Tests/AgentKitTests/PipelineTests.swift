import Testing
import Foundation
@testable import AgentKit

// MARK: - Test Agent that tracks invocations

final class InvocationTracker: @unchecked Sendable {
    private let lock = NSLock()
    private var _invocations: [String] = []
    var invocations: [String] {
        lock.lock()
        defer { lock.unlock() }
        return _invocations
    }
    func record(_ agentID: String) {
        lock.lock()
        defer { lock.unlock() }
        _invocations.append(agentID)
    }
}

struct TrackingAgent: Agent {
    static var id: String { _id }
    static var displayName: String { _id }

    // Workaround: static properties on generic/protocol types
    private let _idValue: String
    private static var _id: String { "tracking" }

    let model: ModelPreference = .cheapest
    let systemPrompt = "Test"
    let tracker: InvocationTracker

    let agentID: String

    init(id: String, tracker: InvocationTracker) {
        self.agentID = id
        self._idValue = id
        self.tracker = tracker
    }

    func buildPrompt(context: AgentContext) async throws -> String {
        tracker.record(agentID)
        return "test"
    }
}

// MARK: - Pipeline Tests

@Suite("Pipeline")
struct PipelineTests {
    @Test func sequentialPipeline() async throws {
        let tracker = InvocationTracker()
        let provider = MockProvider(responses: [
            CompletionResponse(message: .assistant("R1"), finishReason: .stop),
            CompletionResponse(message: .assistant("R2"), finishReason: .stop),
        ])
        let context = AgentContext(provider: provider)

        let pipeline = Pipeline("test") {
            Step(TrackingAgent(id: "a1", tracker: tracker))
            Step(TrackingAgent(id: "a2", tracker: tracker))
        }

        let session = try await pipeline.run(context: context)
        #expect(tracker.invocations == ["a1", "a2"])
        #expect(session.metrics.stepCount == 2)
    }

    @Test func parallelPipeline() async throws {
        let tracker = InvocationTracker()
        let provider = MockProvider(responses: [
            CompletionResponse(message: .assistant("R1"), finishReason: .stop),
            CompletionResponse(message: .assistant("R2"), finishReason: .stop),
        ])
        let context = AgentContext(provider: provider)

        let pipeline = Pipeline("test") {
            Parallel {
                TrackingAgent(id: "p1", tracker: tracker)
                TrackingAgent(id: "p2", tracker: tracker)
            }
        }

        let session = try await pipeline.run(context: context)
        // Both agents should have run (order may vary due to parallelism)
        #expect(tracker.invocations.count == 2)
        #expect(Set(tracker.invocations) == Set(["p1", "p2"]))
        #expect(session.metrics.stepCount == 2)
    }

    @Test func pipelineModifiers() {
        let pipeline = Pipeline("test") {
            Step(TrackingAgent(id: "a", tracker: InvocationTracker()))
        }
        .checkpoint(.afterEachStep)
        .costBudget(.daily(cents: 50))
        .trace(.enabled(level: .info))

        #expect(pipeline.checkpointPolicy == .afterEachStep)
        #expect(pipeline.costBudgetConfig == .daily(cents: 50))
        if case .enabled(let level) = pipeline.traceConfig {
            #expect(level == .info)
        } else {
            Issue.record("Expected enabled trace config")
        }
    }
}

// MARK: - ChainOrchestrator Tests

@Suite("ChainOrchestrator")
struct ChainOrchestratorTests {
    @Test func chainsAgentsSequentially() async throws {
        let tracker = InvocationTracker()
        let provider = MockProvider(responses: [
            CompletionResponse(message: .assistant("R1"), finishReason: .stop),
            CompletionResponse(message: .assistant("R2"), finishReason: .stop),
        ])
        let context = AgentContext(provider: provider)

        let chain = ChainOrchestrator(agents: [
            TrackingAgent(id: "c1", tracker: tracker),
            TrackingAgent(id: "c2", tracker: tracker),
        ])

        let result = try await chain.run(input: "test", context: context)
        #expect(tracker.invocations == ["c1", "c2"])
        if case .finalOutput(let msg, _) = result {
            #expect(msg.text == "R2")
        }
    }
}

// MARK: - ParallelOrchestrator Tests

@Suite("ParallelOrchestrator")
struct ParallelOrchestratorTests {
    @Test func runsAgentsInParallel() async throws {
        let tracker = InvocationTracker()
        let provider = MockProvider(responses: [
            CompletionResponse(message: .assistant("R1"), finishReason: .stop),
            CompletionResponse(message: .assistant("R2"), finishReason: .stop),
        ])
        let context = AgentContext(provider: provider)

        let orch = ParallelOrchestrator(agents: [
            TrackingAgent(id: "p1", tracker: tracker),
            TrackingAgent(id: "p2", tracker: tracker),
        ])

        let results = try await orch.run(input: "test", context: context)
        #expect(results.count == 2)
        #expect(tracker.invocations.count == 2)
    }
}

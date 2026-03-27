import Testing
import Foundation
@testable import AgentKit

// MARK: - Test Helpers

/// A thread-safe mock LLM provider that returns pre-configured responses.
actor MockProviderState {
    var responses: [CompletionResponse]
    var callIndex = 0
    var recordedRequests: [CompletionRequest] = []

    init(responses: [CompletionResponse]) {
        self.responses = responses
    }

    func nextResponse(for request: CompletionRequest) throws -> CompletionResponse {
        recordedRequests.append(request)
        guard callIndex < responses.count else {
            throw MockProvider.TestError.noMoreResponses
        }
        let response = responses[callIndex]
        callIndex += 1
        return response
    }
}

struct MockProvider: LLMProvider {
    let state: MockProviderState

    var capabilities: Set<LLMCapability> { [.streaming, .toolCalling] }
    var isAvailable: Bool { true }

    var recordedRequests: [CompletionRequest] {
        get async { await state.recordedRequests }
    }

    init(responses: [CompletionResponse]) {
        self.state = MockProviderState(responses: responses)
    }

    func complete(_ request: CompletionRequest) async throws -> CompletionResponse {
        try await state.nextResponse(for: request)
    }

    func stream(_ request: CompletionRequest) -> AsyncThrowingStream<StreamChunk, Error> {
        AsyncThrowingStream { continuation in
            continuation.finish(throwing: TestError.notImplemented)
        }
    }

    enum TestError: Error {
        case noMoreResponses
        case notImplemented
    }
}

/// A simple test agent.
struct TestAgent: Agent {
    static let id = "test_agent"
    static let displayName = "Test Agent"
    let model: ModelPreference = .cheapest
    let systemPrompt = "You are a test agent."
    let tools: ToolSet

    init(tools: ToolSet = .empty) {
        self.tools = tools
    }

    func buildPrompt(context: AgentContext) async throws -> String {
        "Test input"
    }
}

/// A simple tool for testing.
struct AddTool: Tool {
    static let name = "add"
    static let description = "Add two numbers"

    struct Input: ToolInput { let a: Int; let b: Int }
    struct Output: ToolOutput { let result: Int }

    func call(_ input: Input) async throws -> Output {
        Output(result: input.a + input.b)
    }
}

// MARK: - AgentRunner Tests

@Suite("AgentRunner")
struct AgentRunnerTests {
    @Test func singleTurnCompletion() async throws {
        let provider = MockProvider(responses: [
            CompletionResponse(
                message: .assistant("Hello from the model!"),
                usage: TokenUsage(inputTokens: 10, outputTokens: 5),
                finishReason: .stop,
                model: "test-model"
            ),
        ])
        let context = AgentContext(provider: provider)
        let runner = AgentRunner(maxIterations: 5)
        let result = try await runner.run(agent: TestAgent(), context: context)

        guard case .finalOutput(let message, let metrics) = result else {
            Issue.record("Expected finalOutput")
            return
        }
        #expect(message.text == "Hello from the model!")
        #expect(metrics.stepCount == 1)
        #expect(metrics.totalTokenUsage.inputTokens == 10)
    }

    @Test func toolCallLoop() async throws {
        let toolUseMessage = Message(
            role: .assistant,
            content: [.toolUse(ToolUseContent(
                id: "tc_1",
                name: "add",
                argumentsJSON: #"{"a":2,"b":3}"#
            ))]
        )

        let provider = MockProvider(responses: [
            // First call: model requests tool use
            CompletionResponse(
                message: toolUseMessage,
                usage: TokenUsage(inputTokens: 20, outputTokens: 10),
                finishReason: .toolUse,
                model: "test-model"
            ),
            // Second call: model returns final answer
            CompletionResponse(
                message: .assistant("The sum is 5"),
                usage: TokenUsage(inputTokens: 30, outputTokens: 8),
                finishReason: .stop,
                model: "test-model"
            ),
        ])

        let addTool = AnyTool(AddTool(), inputSchema: .object(
            properties: ["a": .integer(), "b": .integer()],
            required: ["a", "b"]
        ))
        let tools = ToolSet(tools: [addTool])
        let context = AgentContext(provider: provider)
        let runner = AgentRunner(maxIterations: 5)
        let result = try await runner.run(agent: TestAgent(tools: tools), context: context)

        guard case .finalOutput(let message, let metrics) = result else {
            Issue.record("Expected finalOutput")
            return
        }
        #expect(message.text == "The sum is 5")
        #expect(metrics.stepCount == 2)
        let recorded = await provider.recordedRequests
        #expect(recorded.count == 2)
        // Second request should include tool result in conversation
        let secondConversation = recorded[1].conversation
        #expect(secondConversation.count >= 3) // user, assistant (tool use), tool result
    }

    @Test func maxIterationsExceeded() async throws {
        // Provider always returns tool calls — should hit max iterations
        let toolUseMessage = Message(
            role: .assistant,
            content: [.toolUse(ToolUseContent(
                id: "tc_1",
                name: "add",
                argumentsJSON: #"{"a":1,"b":1}"#
            ))]
        )
        let response = CompletionResponse(
            message: toolUseMessage,
            usage: TokenUsage(),
            finishReason: .toolUse,
            model: "test-model"
        )
        let provider = MockProvider(responses: Array(repeating: response, count: 5))

        let addTool = AnyTool(AddTool(), inputSchema: .object(
            properties: ["a": .integer(), "b": .integer()],
            required: ["a", "b"]
        ))
        let context = AgentContext(provider: provider)
        let runner = AgentRunner(maxIterations: 3)

        await #expect(throws: AgentError.self) {
            _ = try await runner.run(
                agent: TestAgent(tools: ToolSet(tools: [addTool])),
                context: context
            )
        }
    }
}

// MARK: - ToolExecutor Tests

@Suite("ToolExecutor")
struct ToolExecutorTests {
    @Test func parallelExecution() async throws {
        let addTool = AnyTool(AddTool(), inputSchema: .object(
            properties: ["a": .integer(), "b": .integer()],
            required: ["a", "b"]
        ))
        let executor = ToolExecutor(toolSet: ToolSet(tools: [addTool]))

        let calls = [
            ToolUseContent(id: "tc_1", name: "add", argumentsJSON: #"{"a":1,"b":2}"#),
            ToolUseContent(id: "tc_2", name: "add", argumentsJSON: #"{"a":10,"b":20}"#),
        ]

        let results = try await executor.execute(
            toolCalls: calls,
            context: ToolContext(agentID: "test")
        )

        #expect(results.count == 2)
        #expect(results[0].content.first != nil)
        #expect(results[1].content.first != nil)
        // Verify ordering matches input
        if case .toolResult(let r) = results[0].content.first {
            #expect(r.toolCallID == "tc_1")
            #expect(r.content.contains("3"))
        }
        if case .toolResult(let r) = results[1].content.first {
            #expect(r.toolCallID == "tc_2")
            #expect(r.content.contains("30"))
        }
    }

    @Test func unknownToolReturnsError() async throws {
        let executor = ToolExecutor(toolSet: .empty)
        let calls = [
            ToolUseContent(id: "tc_1", name: "nonexistent", argumentsJSON: "{}"),
        ]
        let results = try await executor.execute(
            toolCalls: calls,
            context: ToolContext(agentID: "test")
        )
        #expect(results.count == 1)
        if case .toolResult(let r) = results[0].content.first {
            #expect(r.content.contains("not found"))
        } else {
            Issue.record("Expected tool result content")
        }
    }
}

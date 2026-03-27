import Testing
import Foundation
@testable import AgentKit

// MARK: - JSONValue Tests

@Suite("JSONValue")
struct JSONValueTests {
    @Test func codableRoundTrip() throws {
        let value: JSONValue = [
            "name": "test",
            "count": 42,
            "enabled": true,
            "tags": ["a", "b"],
            "nested": ["x": 1.5],
            "nothing": nil,
        ]
        let data = try JSONEncoder().encode(value)
        let decoded = try JSONDecoder().decode(JSONValue.self, from: data)
        #expect(decoded == value)
    }

    @Test func subscriptAccess() {
        let value: JSONValue = ["key": "value", "num": 10]
        #expect(value["key"]?.stringValue == "value")
        #expect(value["num"]?.intValue == 10)
        #expect(value["missing"] == nil)
    }

    @Test func arraySubscript() {
        let value: JSONValue = [1, 2, 3]
        #expect(value[0]?.intValue == 1)
        #expect(value[5] == nil)
    }

    @Test func literals() {
        let null: JSONValue = nil
        #expect(null.isNull)
        let b: JSONValue = true
        #expect(b.boolValue == true)
        let s: JSONValue = "hello"
        #expect(s.stringValue == "hello")
    }
}

// MARK: - JSONSchema Tests

@Suite("JSONSchema")
struct JSONSchemaTests {
    @Test func objectSchemaRoundTrip() throws {
        let schema: JSONSchema = .object(
            properties: [
                "name": .string(description: "The name"),
                "age": .integer(),
                "tags": .array(items: .string()),
            ],
            required: ["name"]
        )
        let data = try JSONEncoder().encode(schema)
        let decoded = try JSONDecoder().decode(JSONSchema.self, from: data)
        #expect(decoded == schema)
    }

    @Test func enumSchemaRoundTrip() throws {
        let schema: JSONSchema = .enumeration(values: ["a", "b", "c"], description: "Pick one")
        let data = try JSONEncoder().encode(schema)
        let decoded = try JSONDecoder().decode(JSONSchema.self, from: data)
        #expect(decoded == schema)
    }
}

// MARK: - Message Tests

@Suite("Message")
struct MessageTests {
    @Test func textConvenience() {
        let msg = Message.user("Hello")
        #expect(msg.role == .user)
        #expect(msg.text == "Hello")
    }

    @Test func codableRoundTrip() throws {
        let msg = Message.assistant("Response text")
        let data = try JSONEncoder().encode(msg)
        let decoded = try JSONDecoder().decode(Message.self, from: data)
        #expect(decoded.role == .assistant)
        #expect(decoded.text == "Response text")
        #expect(decoded.id == msg.id)
    }

    @Test func toolResultMessage() {
        let msg = Message.toolResult(toolCallID: "tc_1", content: "result")
        #expect(msg.role == .tool)
        if case .toolResult(let result) = msg.content.first {
            #expect(result.toolCallID == "tc_1")
            #expect(result.content == "result")
        } else {
            Issue.record("Expected tool result content")
        }
    }
}

// MARK: - Conversation Tests

@Suite("Conversation")
struct ConversationTests {
    @Test func appendAndCount() {
        var conv = Conversation(systemPrompt: "You are helpful.")
        conv.appendUser("Hi")
        conv.appendAssistant("Hello!")
        #expect(conv.count == 2)
        #expect(conv.systemPrompt == "You are helpful.")
    }

    @Test func tail() {
        var conv = Conversation(systemPrompt: "sys")
        for i in 0..<5 { conv.appendUser("msg \(i)") }
        let trimmed = conv.tail(2)
        #expect(trimmed.count == 2)
        #expect(trimmed.systemPrompt == "sys")
        #expect(trimmed.messages.first?.text == "msg 3")
    }
}

// MARK: - Checkpoint Tests

@Suite("InMemoryCheckpointStore")
struct CheckpointTests {
    @Test func saveAndLoad() async throws {
        let store = InMemoryCheckpointStore()
        let cp = Checkpoint(agentID: "agent1", conversation: Conversation(), stepIndex: 3)
        try await store.save(cp)
        let loaded = try await store.load(id: cp.id)
        #expect(loaded?.agentID == "agent1")
        #expect(loaded?.stepIndex == 3)
    }

    @Test func latestForAgent() async throws {
        let store = InMemoryCheckpointStore()
        let cp1 = Checkpoint(agentID: "a", conversation: Conversation(), stepIndex: 1)
        let cp2 = Checkpoint(agentID: "a", conversation: Conversation(), stepIndex: 2)
        let cp3 = Checkpoint(agentID: "b", conversation: Conversation(), stepIndex: 5)
        try await store.save(cp1)
        try await store.save(cp2)
        try await store.save(cp3)
        let latest = try await store.latest(forAgent: "a")
        #expect(latest?.stepIndex == 2)
    }

    @Test func delete() async throws {
        let store = InMemoryCheckpointStore()
        let cp = Checkpoint(agentID: "a", conversation: Conversation(), stepIndex: 1)
        try await store.save(cp)
        try await store.delete(id: cp.id)
        let loaded = try await store.load(id: cp.id)
        #expect(loaded == nil)
    }
}

// MARK: - InMemoryMessageStore Tests

@Suite("InMemoryMessageStore")
struct InMemoryMessageStoreTests {
    struct TestMessage: AgentMessage {
        static let channel = "test"
        let id: UUID
        let title: String
        var priority: MessagePriority = .normal
        var expiresAt: Date? = nil

        init(title: String, priority: MessagePriority = .normal) {
            self.id = UUID()
            self.title = title
            self.priority = priority
        }
    }

    @Test func publishAndQuery() async throws {
        let store = InMemoryMessageStore()
        try await store.publish(TestMessage(title: "A"))
        try await store.publish(TestMessage(title: "B"))
        let all = try await store.messages(TestMessage.self, where: .all, limit: 100)
        #expect(all.count == 2)
    }

    @Test func statusFiltering() async throws {
        let store = InMemoryMessageStore()
        try await store.publish(TestMessage(title: "A"))
        try await store.publish(TestMessage(title: "B"))
        let pending = try await store.messages(TestMessage.self, where: .status(.pending), limit: 100)
        #expect(pending.count == 2)
        try await store.updateStatus(TestMessage.self, from: .pending, to: .scheduled)
        let afterUpdate = try await store.messages(TestMessage.self, where: .status(.pending), limit: 100)
        #expect(afterUpdate.count == 0)
        let scheduled = try await store.messages(TestMessage.self, where: .status(.scheduled), limit: 100)
        #expect(scheduled.count == 2)
    }

    @Test func priorityOrdering() async throws {
        let store = InMemoryMessageStore()
        try await store.publish(TestMessage(title: "Low", priority: .low))
        try await store.publish(TestMessage(title: "High", priority: .high))
        try await store.publish(TestMessage(title: "Normal", priority: .normal))
        let all = try await store.messages(TestMessage.self, where: .all, limit: 100)
        #expect(all.first?.title == "High")
        #expect(all.last?.title == "Low")
    }

    @Test func messageCount() async throws {
        let store = InMemoryMessageStore()
        try await store.publish(TestMessage(title: "A"))
        try await store.publish(TestMessage(title: "B"))
        let count = try await store.messageCount(TestMessage.self, where: .all)
        #expect(count == 2)
    }
}

// MARK: - TokenUsage Tests

@Suite("TokenUsage")
struct TokenUsageTests {
    @Test func addition() {
        let a = TokenUsage(inputTokens: 10, outputTokens: 20, cachedInputTokens: 5)
        let b = TokenUsage(inputTokens: 30, outputTokens: 40, cachedInputTokens: 10)
        let sum = a + b
        #expect(sum.inputTokens == 40)
        #expect(sum.outputTokens == 60)
        #expect(sum.cachedInputTokens == 15)
        #expect(sum.totalTokens == 100)
    }
}

// MARK: - CostCalculator Tests

@Suite("CostCalculator")
struct CostCalculatorTests {
    @Test func defaultCalculator() {
        let usage = TokenUsage(inputTokens: 1000, outputTokens: 500)
        let cost = CostCalculator.default.cost(for: usage, model: .gpt4oMini)
        #expect(cost != nil)
        #expect(cost! > 0)
    }

    @Test func unknownModelReturnsNil() {
        let usage = TokenUsage(inputTokens: 100, outputTokens: 50)
        let cost = CostCalculator.default.cost(for: usage, model: "unknown-model")
        #expect(cost == nil)
    }
}

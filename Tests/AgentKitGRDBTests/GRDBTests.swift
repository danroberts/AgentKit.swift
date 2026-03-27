import Testing
import Foundation
@testable import AgentKit
@testable import AgentKitGRDB

// MARK: - Test Message Type

struct TestMessage: AgentMessage {
    static let channel = "test"
    var id: UUID
    var priority: MessagePriority
    var expiresAt: Date?
    var text: String

    init(text: String, priority: MessagePriority = .normal) {
        self.id = UUID()
        self.priority = priority
        self.expiresAt = nil
        self.text = text
    }
}

// MARK: - Database Helper

func makeTestDB() throws -> DatabaseManager {
    try DatabaseManager.inMemory()
}

// MARK: - GRDBMessageStore Tests

@Suite("GRDBMessageStore")
struct GRDBMessageStoreTests {

    @Test func publishAndQuery() async throws {
        let db = try makeTestDB()
        let store = GRDBMessageStore(databaseManager: db)

        let msg = TestMessage(text: "hello")
        try await store.publish(msg)

        let results = try await store.messages(TestMessage.self, where: .all, limit: 10)
        #expect(results.count == 1)
        #expect(results.first?.text == "hello")
    }

    @Test func statusFiltering() async throws {
        let db = try makeTestDB()
        let store = GRDBMessageStore(databaseManager: db)

        try await store.publish(TestMessage(text: "a"))
        try await store.publish(TestMessage(text: "b"))

        // All start as pending
        let pending = try await store.messages(TestMessage.self, where: .status(.pending), limit: 10)
        #expect(pending.count == 2)

        // Update status
        try await store.updateStatus(TestMessage.self, from: .pending, to: .consumed)

        let consumed = try await store.messages(TestMessage.self, where: .status(.consumed), limit: 10)
        #expect(consumed.count == 2)

        let pendingAfter = try await store.messages(TestMessage.self, where: .status(.pending), limit: 10)
        #expect(pendingAfter.count == 0)
    }

    @Test func messageCount() async throws {
        let db = try makeTestDB()
        let store = GRDBMessageStore(databaseManager: db)

        try await store.publish(TestMessage(text: "a"))
        try await store.publish(TestMessage(text: "b"))
        try await store.publish(TestMessage(text: "c"))

        let count = try await store.messageCount(TestMessage.self, where: .all)
        #expect(count == 3)
    }

    @Test func priorityOrdering() async throws {
        let db = try makeTestDB()
        let store = GRDBMessageStore(databaseManager: db)

        try await store.publish(TestMessage(text: "low", priority: .low))
        try await store.publish(TestMessage(text: "critical", priority: .critical))
        try await store.publish(TestMessage(text: "normal", priority: .normal))

        let results = try await store.messages(TestMessage.self, where: .all, limit: 10)
        #expect(results.first?.text == "critical")
        #expect(results.last?.text == "low")
    }
}

// MARK: - GRDBCheckpointStore Tests

@Suite("GRDBCheckpointStore")
struct GRDBCheckpointStoreTests {

    @Test func saveAndLoad() async throws {
        let db = try makeTestDB()
        let store = GRDBCheckpointStore(databaseManager: db)

        let conversation = Conversation(systemPrompt: "test")
        let checkpoint = Checkpoint(
            agentID: "agent-1",
            conversation: conversation,
            stepIndex: 3
        )

        try await store.save(checkpoint)
        let loaded = try await store.load(id: checkpoint.id)

        #expect(loaded != nil)
        #expect(loaded?.agentID == "agent-1")
        #expect(loaded?.stepIndex == 3)
    }

    @Test func latest() async throws {
        let db = try makeTestDB()
        let store = GRDBCheckpointStore(databaseManager: db)

        let conv = Conversation(systemPrompt: "test")
        let cp1 = Checkpoint(agentID: "agent-1", conversation: conv, stepIndex: 1, createdAt: Date(timeIntervalSince1970: 1000))
        let cp2 = Checkpoint(agentID: "agent-1", conversation: conv, stepIndex: 5, createdAt: Date(timeIntervalSince1970: 2000))

        try await store.save(cp1)
        try await store.save(cp2)

        let latest = try await store.latest(forAgent: "agent-1")
        #expect(latest?.stepIndex == 5)
    }

    @Test func delete() async throws {
        let db = try makeTestDB()
        let store = GRDBCheckpointStore(databaseManager: db)

        let conv = Conversation(systemPrompt: "test")
        let cp = Checkpoint(agentID: "agent-1", conversation: conv, stepIndex: 1)

        try await store.save(cp)
        try await store.delete(id: cp.id)

        let loaded = try await store.load(id: cp.id)
        #expect(loaded == nil)
    }
}

// MARK: - GRDBMemoryStore Tests

@Suite("GRDBMemoryStore")
struct GRDBMemoryStoreTests {

    @Test func recordAndRetrieve() async throws {
        let db = try makeTestDB()
        let store = GRDBMemoryStore(databaseManager: db)

        try await store.record(EpisodicMemory(content: "User likes jazz", importance: 0.8, tags: ["music", "preference"]))
        try await store.record(EpisodicMemory(content: "User dislikes country", importance: 0.6, tags: ["music", "preference"]))

        let memories = try await store.retrieve(
            tags: ["music"],
            limit: 10,
            strategy: .tagAndRecency(recencyWeight: 0.3, relevanceWeight: 0.5, importanceWeight: 0.2)
        )
        #expect(memories.count == 2)
    }

    @Test func coreMemory() async throws {
        let db = try makeTestDB()
        let store = GRDBMemoryStore(databaseManager: db)

        try await store.setCoreMemory(for: "dj", content: "Always upbeat")
        let core = try await store.coreMemory(for: "dj")
        #expect(core.contains("upbeat"))
    }
}

// MARK: - GRDBMetricsStore Tests

@Suite("GRDBMetricsStore")
struct GRDBMetricsStoreTests {

    @Test func recordAndQueryMetrics() async throws {
        let db = try makeTestDB()
        let store = GRDBMetricsStore(databaseManager: db)

        let step = StepMetrics(
            stepIndex: 0,
            tokenUsage: TokenUsage(inputTokens: 100, outputTokens: 50),
            latency: 1.5,
            model: "claude-4-sonnet",
            toolCalls: ["search"],
            timestamp: Date()
        )

        try await store.record(agentID: "agent-1", runID: "run-1", step: step)

        let usage = try await store.totalUsage(forAgent: "agent-1")
        #expect(usage.inputTokens == 100)
        #expect(usage.outputTokens == 50)

        let count = try await store.runCount(forAgent: "agent-1")
        #expect(count == 1)
    }

    @Test func metricsForRun() async throws {
        let db = try makeTestDB()
        let store = GRDBMetricsStore(databaseManager: db)

        for i in 0..<3 {
            let step = StepMetrics(
                stepIndex: i,
                tokenUsage: TokenUsage(inputTokens: 100, outputTokens: 50),
                latency: 0.5,
                model: "claude-4-sonnet",
                toolCalls: [],
                timestamp: Date()
            )
            try await store.record(agentID: "agent-1", runID: "run-1", step: step)
        }

        let steps = try await store.metrics(forRun: "run-1")
        #expect(steps.count == 3)
        #expect(steps[0].stepIndex == 0)
        #expect(steps[2].stepIndex == 2)
    }
}

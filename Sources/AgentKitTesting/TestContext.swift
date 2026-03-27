import AgentKit
import Foundation

/// A convenience builder for creating test `AgentContext` instances.
///
/// Usage:
/// ```swift
/// let context = TestContext.make(
///     provider: MockLLMProvider(responses: [.text("Hello")]),
///     messages: [myTestMessage1, myTestMessage2]
/// )
/// ```
public enum TestContext {
    /// Create an `AgentContext` with mock dependencies for testing.
    public static func make(
        provider: any LLMProvider = MockLLMProvider(responses: []),
        messageStore: any MessageStore = InMemoryMessageStore(),
        checkpointStore: (any CheckpointStore)? = InMemoryCheckpointStore(),
        memoryStore: (any MemoryStore)? = InMemoryMemoryStore()
    ) -> AgentContext {
        AgentContext(
            provider: provider,
            messageStore: messageStore,
            checkpointStore: checkpointStore,
            memoryStore: memoryStore
        )
    }

    /// Create an `AgentContext` pre-seeded with agent messages.
    public static func make(
        provider: any LLMProvider = MockLLMProvider(responses: []),
        seedMessages: [any AgentMessage]
    ) async throws -> AgentContext {
        let store = InMemoryMessageStore()
        for message in seedMessages {
            try await publishAny(message, to: store)
        }
        return AgentContext(
            provider: provider,
            messageStore: store,
            checkpointStore: InMemoryCheckpointStore(),
            memoryStore: InMemoryMemoryStore()
        )
    }

    private static func publishAny(_ message: any AgentMessage, to store: InMemoryMessageStore) async throws {
        // Use the concrete type's publish through the protocol
        try await store.publish(message)
    }
}

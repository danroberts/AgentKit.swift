import Foundation

/// A serializable snapshot of agent execution state.
///
/// Used for checkpoint-resume across app lifecycle events (background transition, crash).
public struct Checkpoint: Sendable, Codable, Identifiable {
    public let id: String
    public let agentID: String
    public let conversation: Conversation
    public let stepIndex: Int
    public let metadata: [String: String]
    public let createdAt: Date

    public init(
        id: String = UUID().uuidString,
        agentID: String,
        conversation: Conversation,
        stepIndex: Int,
        metadata: [String: String] = [:],
        createdAt: Date = Date()
    ) {
        self.id = id
        self.agentID = agentID
        self.conversation = conversation
        self.stepIndex = stepIndex
        self.metadata = metadata
        self.createdAt = createdAt
    }
}

/// Protocol for persisting and loading checkpoints.
public protocol CheckpointStore: Sendable {
    func save(_ checkpoint: Checkpoint) async throws
    func load(id: String) async throws -> Checkpoint?
    func latest(forAgent agentID: String) async throws -> Checkpoint?
    func delete(id: String) async throws
}

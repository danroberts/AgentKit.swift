/// An in-memory implementation of `CheckpointStore` for testing and development.
public actor InMemoryCheckpointStore: CheckpointStore {
    private var checkpoints: [String: Checkpoint] = [:]

    public init() {}

    public func save(_ checkpoint: Checkpoint) async throws {
        checkpoints[checkpoint.id] = checkpoint
    }

    public func load(id: String) async throws -> Checkpoint? {
        checkpoints[id]
    }

    public func latest(forAgent agentID: String) async throws -> Checkpoint? {
        checkpoints.values
            .filter { $0.agentID == agentID }
            .max { $0.createdAt < $1.createdAt }
    }

    public func delete(id: String) async throws {
        checkpoints.removeValue(forKey: id)
    }
}

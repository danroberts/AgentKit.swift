import Foundation

/// A handle to a running or completed pipeline execution.
///
/// Provides access to output streams and metrics.
public final class PipelineSession: Sendable {
    private let _metrics: RunMetrics
    private let _messageStore: any MessageStore

    init(metrics: RunMetrics, messageStore: any MessageStore) {
        self._metrics = metrics
        self._messageStore = messageStore
    }

    /// Get the accumulated metrics for this pipeline run.
    public var metrics: RunMetrics { _metrics }

    /// Query output messages of a given type from the message store.
    public func output<M: AgentMessage>(_ type: M.Type) async throws -> [M] {
        try await _messageStore.messages(type, where: .all, limit: .max)
    }
}

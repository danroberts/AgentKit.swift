import Foundation
import GRDB
import AgentKit

/// Persists and queries step-level execution metrics.
public struct GRDBMetricsStore: Sendable {
    private let dbPool: DatabasePool

    public init(dbPool: DatabasePool) {
        self.dbPool = dbPool
    }

    public init(databaseManager: DatabaseManager) {
        self.dbPool = databaseManager.dbPool
    }

    /// Record a single step's metrics.
    public func record(
        agentID: String,
        runID: String,
        step: StepMetrics
    ) async throws {
        let toolCallsJSON = try JSONEncoder().encode(step.toolCalls)
        let record = StepMetricsRecord(
            id: nil,
            agentID: agentID,
            runID: runID,
            stepIndex: step.stepIndex,
            inputTokens: step.tokenUsage.inputTokens,
            outputTokens: step.tokenUsage.outputTokens,
            cachedInputTokens: step.tokenUsage.cachedInputTokens,
            latency: step.latency,
            model: step.model,
            toolCalls: String(data: toolCallsJSON, encoding: .utf8) ?? "[]",
            timestamp: step.timestamp
        )
        try await dbPool.write { db in
            try record.insert(db)
        }
    }

    /// Record all steps from a run.
    public func record(
        agentID: String,
        runID: String,
        metrics: RunMetrics
    ) async throws {
        for step in metrics.steps {
            try await record(agentID: agentID, runID: runID, step: step)
        }
    }

    /// Query total token usage for an agent.
    public func totalUsage(forAgent agentID: String) async throws -> TokenUsage {
        try await dbPool.read { db -> TokenUsage in
            let row = try Row.fetchOne(db, sql: """
                SELECT
                    COALESCE(SUM(inputTokens), 0) as totalInput,
                    COALESCE(SUM(outputTokens), 0) as totalOutput,
                    COALESCE(SUM(cachedInputTokens), 0) as totalCached
                FROM stepMetrics WHERE agentID = ?
                """, arguments: [agentID])

            guard let row else { return TokenUsage() }
            return TokenUsage(
                inputTokens: row["totalInput"],
                outputTokens: row["totalOutput"],
                cachedInputTokens: row["totalCached"]
            )
        }
    }

    /// Query metrics for a specific run.
    public func metrics(forRun runID: String) async throws -> [StepMetrics] {
        let records = try await dbPool.read { db in
            try StepMetricsRecord
                .filter(Column("runID") == runID)
                .order(Column("stepIndex").asc)
                .fetchAll(db)
        }
        return records.map { record in
            let toolCalls = (try? JSONDecoder().decode([String].self, from: Data(record.toolCalls.utf8))) ?? []
            return StepMetrics(
                stepIndex: record.stepIndex,
                tokenUsage: TokenUsage(
                    inputTokens: record.inputTokens,
                    outputTokens: record.outputTokens,
                    cachedInputTokens: record.cachedInputTokens
                ),
                latency: record.latency,
                model: record.model,
                toolCalls: toolCalls,
                timestamp: record.timestamp
            )
        }
    }

    /// Count total runs for an agent.
    public func runCount(forAgent agentID: String) async throws -> Int {
        try await dbPool.read { db in
            let count = try Int.fetchOne(db, sql: """
                SELECT COUNT(DISTINCT runID) FROM stepMetrics WHERE agentID = ?
                """, arguments: [agentID])
            return count ?? 0
        }
    }
}

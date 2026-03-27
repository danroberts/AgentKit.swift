import Foundation
import GRDB

/// GRDB record for step-level execution metrics.
struct StepMetricsRecord: Codable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "stepMetrics"

    var id: Int64?
    var agentID: String
    var runID: String
    var stepIndex: Int
    var inputTokens: Int
    var outputTokens: Int
    var cachedInputTokens: Int
    var latency: Double
    var model: String
    var toolCalls: String  // JSON-encoded [String]
    var timestamp: Date
}

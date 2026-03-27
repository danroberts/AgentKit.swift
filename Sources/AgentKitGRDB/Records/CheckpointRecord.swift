import Foundation
import GRDB

/// GRDB record for checkpoints.
struct CheckpointRecord: Codable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "checkpoint"

    var id: String
    var agentID: String
    var conversationData: Data
    var stepIndex: Int
    var metadata: Data
    var createdAt: Date
}

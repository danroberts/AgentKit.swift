import Foundation
import GRDB

/// GRDB record for agent messages.
struct AgentMessageRecord: Codable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "agentMessage"

    var id: String
    var channel: String
    var status: String
    var priority: Int
    var payload: Data
    var expiresAt: Date?
    var createdAt: Date
}

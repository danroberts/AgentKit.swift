import Foundation
import GRDB

/// GRDB record for memories.
struct MemoryRecord: Codable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "memory"

    var id: Int64?
    var agentID: String?
    var content: String
    var importance: Double
    var tags: String  // JSON-encoded [String]
    var isCore: Bool
    var createdAt: Date
}

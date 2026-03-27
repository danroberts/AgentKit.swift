import Foundation
import GRDB

/// Manages the GRDB database connection pool and migrations.
///
/// Usage:
/// ```swift
/// let db = try DatabaseManager(path: "path/to/db.sqlite")
/// // or in-memory for testing:
/// let db = try DatabaseManager.inMemory()
/// ```
public actor DatabaseManager {
    public let dbPool: DatabasePool

    /// Create a database manager with a file-based database.
    public init(path: String) throws {
        var config = Configuration()
        config.prepareDatabase { db in
            // WAL mode for concurrent reads
            try db.execute(sql: "PRAGMA journal_mode = WAL")
        }

        dbPool = try DatabasePool(path: path, configuration: config)
        try migrate()
    }

    /// Create an in-memory database (for testing).
    public static func inMemory() throws -> DatabaseManager {
        try DatabaseManager()
    }

    private init() throws {
        var config = Configuration()
        config.prepareDatabase { db in
            try db.execute(sql: "PRAGMA journal_mode = WAL")
        }

        // In-memory database backed by DatabasePool requires a named path
        let tempDir = NSTemporaryDirectory()
        let path = tempDir + "/agentkit-\(UUID().uuidString).sqlite"
        dbPool = try DatabasePool(path: path, configuration: config)
        try migrate()
    }

    private nonisolated func migrate() throws {
        var migrator = DatabaseMigrator()
        Migrations.registerAll(&migrator)
        try migrator.migrate(dbPool)
    }
}

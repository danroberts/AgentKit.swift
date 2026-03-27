import GRDB

/// Database migrations for all AgentKit tables.
enum Migrations {

    static func registerAll(_ migrator: inout DatabaseMigrator) {
        // v1: Initial schema
        migrator.registerMigration("v1") { db in
            // Agent messages (inter-agent communication)
            try db.create(table: "agentMessage") { t in
                t.primaryKey("id", .text).notNull()
                t.column("channel", .text).notNull().indexed()
                t.column("status", .text).notNull().defaults(to: "pending").indexed()
                t.column("priority", .integer).notNull().defaults(to: 1)
                t.column("payload", .blob).notNull()
                t.column("expiresAt", .datetime)
                t.column("createdAt", .datetime).notNull()
            }

            // Checkpoints (agent execution snapshots)
            try db.create(table: "checkpoint") { t in
                t.primaryKey("id", .text).notNull()
                t.column("agentID", .text).notNull().indexed()
                t.column("conversationData", .blob).notNull()
                t.column("stepIndex", .integer).notNull()
                t.column("metadata", .blob).notNull()
                t.column("createdAt", .datetime).notNull()
            }

            // Memories (episodic + core)
            try db.create(table: "memory") { t in
                t.autoIncrementedPrimaryKey("id")
                t.column("agentID", .text).indexed()
                t.column("content", .text).notNull()
                t.column("importance", .double).notNull().defaults(to: 1.0)
                t.column("tags", .text).notNull().defaults(to: "[]")
                t.column("isCore", .boolean).notNull().defaults(to: false)
                t.column("createdAt", .datetime).notNull()
            }

            // Metrics (step-level execution metrics)
            try db.create(table: "stepMetrics") { t in
                t.autoIncrementedPrimaryKey("id")
                t.column("agentID", .text).notNull().indexed()
                t.column("runID", .text).notNull().indexed()
                t.column("stepIndex", .integer).notNull()
                t.column("inputTokens", .integer).notNull()
                t.column("outputTokens", .integer).notNull()
                t.column("cachedInputTokens", .integer).notNull().defaults(to: 0)
                t.column("latency", .double).notNull()
                t.column("model", .text).notNull()
                t.column("toolCalls", .text).notNull().defaults(to: "[]")
                t.column("timestamp", .datetime).notNull()
            }
        }
    }
}

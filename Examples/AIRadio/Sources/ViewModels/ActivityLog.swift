import AgentKit
import Foundation

// MARK: - Log Entry Types

enum LogEntryType: Sendable, Hashable, CaseIterable {
    case started
    case info
    case llmRequest
    case llmResponse
    case toolCall
    case toolResult
    case messagePublish
    case messageQuery
    case completed
    case error

    var label: String {
        switch self {
        case .started: "START"
        case .info: "INFO"
        case .llmRequest: "LLM REQ"
        case .llmResponse: "LLM RES"
        case .toolCall: "TOOL>"
        case .toolResult: "TOOL<"
        case .messagePublish: "MSG PUB"
        case .messageQuery: "MSG QRY"
        case .completed: "DONE"
        case .error: "ERROR"
        }
    }
}

struct LogEntry: Identifiable, Sendable {
    let id = UUID()
    let timestamp = Date()
    let agentName: String
    let type: LogEntryType
    let content: String
    /// Optional expanded detail (full JSON, full response text, etc.)
    let detail: String?

    init(agentName: String, type: LogEntryType, content: String, detail: String? = nil) {
        self.agentName = agentName
        self.type = type
        self.content = content
        self.detail = detail
    }
}

// MARK: - Activity Log Actor

actor ActivityLog {
    private(set) var entries: [LogEntry] = []
    private var continuations: [AsyncStream<LogEntry>.Continuation] = []

    func append(_ entry: LogEntry) {
        entries.append(entry)
        for continuation in continuations {
            continuation.yield(entry)
        }
    }

    func stream() -> AsyncStream<LogEntry> {
        AsyncStream { continuation in
            for entry in entries {
                continuation.yield(entry)
            }
            continuations.append(continuation)
        }
    }

    func removeContinuations() {
        for continuation in continuations {
            continuation.finish()
        }
        continuations.removeAll()
    }
}

// MARK: - Logging LLM Provider Wrapper

/// Wraps any LLMProvider to log all requests and responses to the ActivityLog.
struct LoggingProvider: LLMProvider, Sendable {
    let wrapped: any LLMProvider
    let log: ActivityLog
    /// Which agent is currently using this provider (set per-pipeline-step).
    /// We use a nonisolated(unsafe) var since the pipeline runs agents sequentially
    /// within each step, and parallel agents get their own context.
    let agentLabel: String

    var capabilities: Set<LLMCapability> { wrapped.capabilities }
    var isAvailable: Bool { get async { await wrapped.isAvailable } }

    func complete(_ request: CompletionRequest) async throws -> CompletionResponse {
        // Log the request
        let toolNames = request.tools.map(\.name).joined(separator: ", ")
        let messageCount = request.conversation.count
        let systemSnippet = request.conversation.systemPrompt.map { String($0.prefix(200)) } ?? "(none)"
        let lastUserMsg = request.conversation.messages.last(where: { $0.role == .user })?.text ?? ""
        let userSnippet = String(lastUserMsg.prefix(300))

        let requestSummary = "model=\(request.model.rawValue) msgs=\(messageCount) tools=[\(toolNames)]"
        let requestDetail = """
        Model: \(request.model.rawValue)
        Messages: \(messageCount)
        Tools: [\(toolNames)]
        Cache: \(request.cachePolicy)
        System prompt: \(systemSnippet)...
        Last user message: \(userSnippet)...
        """

        await log.append(LogEntry(
            agentName: agentLabel,
            type: .llmRequest,
            content: requestSummary,
            detail: requestDetail
        ))

        let start = Date()
        let response = try await wrapped.complete(request)
        let elapsed = Date().timeIntervalSince(start)

        // Log the response
        let usage = response.usage
        let responseText = response.message.text
        let toolCalls = response.message.content.compactMap { block -> String? in
            if case .toolUse(let tc) = block {
                return "\(tc.name)(\(String(tc.argumentsJSON.prefix(200))))"
            }
            return nil
        }

        let responseSummary: String
        if !toolCalls.isEmpty {
            responseSummary = "[\(response.finishReason)] tool_calls=[\(toolCalls.joined(separator: ", "))] in=\(usage.inputTokens) out=\(usage.outputTokens) \(String(format: "%.1fs", elapsed))"
        } else {
            let textSnippet = String(responseText.prefix(150)).replacingOccurrences(of: "\n", with: " ")
            responseSummary = "[\(response.finishReason)] \"\(textSnippet)\" in=\(usage.inputTokens) out=\(usage.outputTokens) \(String(format: "%.1fs", elapsed))"
        }

        let responseDetail = """
        Finish reason: \(response.finishReason)
        Model: \(response.model)
        Tokens: input=\(usage.inputTokens) output=\(usage.outputTokens) cached=\(usage.cachedInputTokens)
        Latency: \(String(format: "%.2fs", elapsed))
        \(toolCalls.isEmpty ? "" : "Tool calls:\n" + toolCalls.map { "  - \($0)" }.joined(separator: "\n") + "\n")
        Response text:
        \(responseText)
        """

        await log.append(LogEntry(
            agentName: agentLabel,
            type: .llmResponse,
            content: responseSummary,
            detail: responseDetail
        ))

        return response
    }

    func stream(_ request: CompletionRequest) -> AsyncThrowingStream<StreamChunk, Error> {
        // For now, delegate to wrapped — streaming logging would need more work
        wrapped.stream(request)
    }
}

// MARK: - Logging Message Store Wrapper

/// Wraps any MessageStore to log all publish and query operations.
actor LoggingMessageStore: MessageStore {
    let wrapped: any MessageStore
    let log: ActivityLog

    init(wrapped: any MessageStore, log: ActivityLog) {
        self.wrapped = wrapped
        self.log = log
    }

    func publish<M: AgentMessage>(_ message: M) async throws {
        try await wrapped.publish(message)

        // Build a summary of the message fields
        let jsonData = try JSONEncoder().encode(message)
        let jsonString = String(data: jsonData, encoding: .utf8) ?? "{}"

        await log.append(LogEntry(
            agentName: "MessageStore",
            type: .messagePublish,
            content: "[\(M.channel)] published id=\(message.id.uuidString.prefix(8))",
            detail: "Channel: \(M.channel)\nPriority: \(message.priority)\nPayload:\n\(jsonString)"
        ))
    }

    func messages<M: AgentMessage>(
        _ type: M.Type,
        where query: MessageQuery,
        limit: Int
    ) async throws -> [M] {
        let results = try await wrapped.messages(type, where: query, limit: limit)

        await log.append(LogEntry(
            agentName: "MessageStore",
            type: .messageQuery,
            content: "[\(M.channel)] query=\(query) limit=\(limit) -> \(results.count) results"
        ))

        return results
    }

    func messageCount<M: AgentMessage>(
        _ type: M.Type,
        where query: MessageQuery
    ) async throws -> Int {
        let count = try await wrapped.messageCount(type, where: query)

        await log.append(LogEntry(
            agentName: "MessageStore",
            type: .messageQuery,
            content: "[\(M.channel)] count query=\(query) -> \(count)"
        ))

        return count
    }

    func updateStatus<M: AgentMessage>(
        _ type: M.Type,
        from: MessageStatus,
        to: MessageStatus
    ) async throws {
        try await wrapped.updateStatus(type, from: from, to: to)

        await log.append(LogEntry(
            agentName: "MessageStore",
            type: .messagePublish,
            content: "[\(M.channel)] status update \(from) -> \(to)"
        ))
    }

    func expireMessages<M: AgentMessage>(
        _ type: M.Type,
        olderThan duration: Duration
    ) async throws {
        try await wrapped.expireMessages(type, olderThan: duration)

        await log.append(LogEntry(
            agentName: "MessageStore",
            type: .info,
            content: "[\(M.channel)] expired messages older than \(duration)"
        ))
    }
}

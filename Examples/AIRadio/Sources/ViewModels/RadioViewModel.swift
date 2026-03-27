import AgentKit
import AgentKitAnthropic
import Foundation
import Observation

enum AgentStatus: Sendable {
    case idle
    case running
    case completed
    case failed(String)
}

struct PipelineMetricsData: Sendable {
    let totalInputTokens: Int
    let totalOutputTokens: Int
    let totalCachedTokens: Int
    let totalLatency: TimeInterval
    let stepCount: Int
    let estimatedCost: Decimal
    let perAgentSteps: [String: Int]
}

@MainActor
@Observable
final class RadioViewModel {
    var isRunning = false
    var logEntries: [LogEntry] = []
    var agentStatuses: [String: AgentStatus] = [
        MusicResearcherAgent.displayName: .idle,
        NewsResearcherAgent.displayName: .idle,
        ProducerAgent.displayName: .idle,
        DJAgent.displayName: .idle,
    ]
    var pipelineMetrics: PipelineMetricsData?
    var errorMessage: String?
    var djScriptOutput: String?

    /// Currently selected agent filter (nil = show all)
    var selectedAgentFilter: String?

    var filteredLogEntries: [LogEntry] {
        guard let filter = selectedAgentFilter else { return logEntries }
        return logEntries.filter { $0.agentName == filter }
    }

    private var pipelineTask: Task<Void, Never>?
    private var logStreamTask: Task<Void, Never>?

    static let agentOrder = [
        MusicResearcherAgent.displayName,
        NewsResearcherAgent.displayName,
        ProducerAgent.displayName,
        DJAgent.displayName,
    ]

    /// All possible agent names that appear in logs (for filter UI)
    static let allLogSources = [
        "All",
        "Pipeline",
        MusicResearcherAgent.displayName,
        NewsResearcherAgent.displayName,
        ProducerAgent.displayName,
        DJAgent.displayName,
        "MessageStore",
    ]

    func startShow() {
        guard !isRunning else { return }

        // Reset state
        logEntries = []
        pipelineMetrics = nil
        errorMessage = nil
        djScriptOutput = nil
        selectedAgentFilter = nil
        for key in agentStatuses.keys {
            agentStatuses[key] = .idle
        }

        guard let apiKey = ProcessInfo.processInfo.environment["ANTHROPIC_API_KEY"], !apiKey.isEmpty else {
            errorMessage = "ANTHROPIC_API_KEY environment variable not set. Set it before launching the app."
            return
        }

        isRunning = true

        let log = ActivityLog()
        let rawMessageStore = InMemoryMessageStore()

        let anthropicProvider = AnthropicProvider(configuration: AnthropicConfiguration(
            apiKey: apiKey,
            defaultModel: "claude-sonnet-4-20250514",
            cheapModel: "claude-haiku-4-5-20251001",
            enablePromptCaching: true
        ))

        // Wrap provider and message store with logging
        let loggingProvider = LoggingProvider(
            wrapped: anthropicProvider,
            log: log,
            agentLabel: "LLM"
        )
        let loggingMessageStore = LoggingMessageStore(
            wrapped: rawMessageStore,
            log: log
        )

        // Start consuming log stream for real-time updates
        logStreamTask = Task { [weak self] in
            let stream = await log.stream()
            for await entry in stream {
                self?.handleLogEntry(entry)
            }
        }

        pipelineTask = Task { [weak self] in
            do {
                let pipeline = makeRadioShowPipeline(messageStore: loggingMessageStore, log: log)
                let context = AgentContext(provider: loggingProvider, messageStore: loggingMessageStore)

                await log.append(LogEntry(agentName: "Pipeline", type: .started, content: "Starting AI Radio pipeline..."))
                await log.append(LogEntry(
                    agentName: "Pipeline",
                    type: .info,
                    content: "Pipeline steps: [Parallel(MusicResearcher, NewsResearcher)] -> [Producer] -> [DJ]"
                ))

                let session = try await pipeline.run(context: context)

                // Log completion summary
                let metrics = session.metrics
                let usage = metrics.totalTokenUsage
                let cost = metrics.estimatedCost(calculator: .default)

                await log.append(LogEntry(
                    agentName: "Pipeline",
                    type: .completed,
                    content: "Pipeline finished — \(metrics.stepCount) steps, \(usage.totalTokens) tokens, \(cost) cost",
                    detail: """
                    Total steps: \(metrics.stepCount)
                    Input tokens: \(usage.inputTokens)
                    Output tokens: \(usage.outputTokens)
                    Cached tokens: \(usage.cachedInputTokens)
                    Total latency: \(String(format: "%.2fs", metrics.totalLatency))
                    Estimated cost: \(cost)
                    """
                ))

                // Group steps by model for per-agent breakdown
                var perAgent: [String: Int] = [:]
                for step in metrics.steps {
                    perAgent[step.model, default: 0] += 1
                }

                let metricsData = PipelineMetricsData(
                    totalInputTokens: usage.inputTokens,
                    totalOutputTokens: usage.outputTokens,
                    totalCachedTokens: usage.cachedInputTokens,
                    totalLatency: metrics.totalLatency,
                    stepCount: metrics.stepCount,
                    estimatedCost: cost,
                    perAgentSteps: perAgent
                )

                let djScript = try? await session.output(DJScript.self)

                await MainActor.run {
                    self?.pipelineMetrics = metricsData
                    self?.djScriptOutput = djScript?.first?.fullScript
                    self?.markAllCompleted()
                    self?.isRunning = false
                }
            } catch is CancellationError {
                await log.append(LogEntry(agentName: "Pipeline", type: .info, content: "Pipeline cancelled by user"))
                await MainActor.run {
                    self?.isRunning = false
                }
            } catch {
                await log.append(LogEntry(
                    agentName: "Pipeline",
                    type: .error,
                    content: "Pipeline failed: \(error.localizedDescription)",
                    detail: String(describing: error)
                ))
                await MainActor.run {
                    self?.errorMessage = error.localizedDescription
                    self?.isRunning = false
                }
            }

            await log.removeContinuations()
        }
    }

    func stopShow() {
        pipelineTask?.cancel()
        logStreamTask?.cancel()
    }

    private func handleLogEntry(_ entry: LogEntry) {
        logEntries.append(entry)

        // Update agent status based on log entries
        if entry.type == .started && agentStatuses.keys.contains(entry.agentName) {
            agentStatuses[entry.agentName] = .running
        }
        if entry.type == .error && agentStatuses.keys.contains(entry.agentName) {
            agentStatuses[entry.agentName] = .failed(String(entry.content.prefix(40)))
        }
    }

    private func markAllCompleted() {
        for key in agentStatuses.keys {
            if case .running = agentStatuses[key] {
                agentStatuses[key] = .completed
            } else if case .idle = agentStatuses[key] {
                agentStatuses[key] = .completed
            }
        }
    }
}

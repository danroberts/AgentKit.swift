/// Controls how an agent's LLM requests are dispatched.
public enum ExecutionPolicy: Sendable, Hashable {
    /// Execute requests immediately via the standard API.
    case immediate
    /// Use the provider's batch API for lower cost (typically 50% discount).
    /// Responses may be delayed by minutes to hours.
    case batch
}

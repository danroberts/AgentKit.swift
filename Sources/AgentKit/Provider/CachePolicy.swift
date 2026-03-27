/// Controls prompt caching behavior for LLM requests.
///
/// Some providers (e.g., Anthropic) support caching the system prompt
/// or prefix across requests, reducing cost by up to 90% for repeated calls.
public enum CachePolicy: Sendable, Hashable {
    /// No caching.
    case none
    /// Cache the system prompt for the specified duration.
    case cacheSystemPrompt(ttl: Duration)
}

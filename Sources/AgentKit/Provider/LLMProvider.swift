/// The core abstraction for any LLM backend (cloud or on-device).
///
/// Provider implementations bridge this protocol to specific SDKs
/// (Anthropic, OpenAI, Apple Foundation Models, etc.).
public protocol LLMProvider: Sendable {
    /// Send a completion request and receive a full response.
    func complete(_ request: CompletionRequest) async throws -> CompletionResponse

    /// Send a completion request and receive a stream of incremental chunks.
    func stream(_ request: CompletionRequest) -> AsyncThrowingStream<StreamChunk, Error>

    /// The set of capabilities this provider supports.
    var capabilities: Set<LLMCapability> { get }

    /// Whether this provider is currently available (e.g., device supports on-device model, API key configured).
    var isAvailable: Bool { get async }
}

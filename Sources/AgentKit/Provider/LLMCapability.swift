/// Capabilities that an LLM provider may support.
///
/// Agents and orchestrators can check capabilities before attempting
/// features that aren't universally available.
public enum LLMCapability: String, Sendable, Hashable, Codable {
    case streaming
    case toolCalling
    case structuredOutput
    case vision
    case promptCaching
    case extendedThinking
    case codeExecution
    case batchAPI
}

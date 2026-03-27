/// A model identifier, typically a provider-specific string like "claude-sonnet-4-20250514".
public struct ModelID: Sendable, Hashable, Codable, ExpressibleByStringLiteral, CustomStringConvertible {
    public let rawValue: String

    public init(_ rawValue: String) {
        self.rawValue = rawValue
    }

    public init(stringLiteral value: String) {
        self.rawValue = value
    }

    public var description: String { rawValue }
}

// MARK: - Well-Known Models

extension ModelID {
    // Anthropic
    public static let claude4Opus: ModelID = "claude-opus-4-20250514"
    public static let claude4Sonnet: ModelID = "claude-sonnet-4-20250514"
    public static let claude4Haiku: ModelID = "claude-haiku-4-5-20251001"

    // OpenAI
    public static let gpt4o: ModelID = "gpt-4o"
    public static let gpt4oMini: ModelID = "gpt-4o-mini"
    public static let o1: ModelID = "o1"
    public static let o3Mini: ModelID = "o3-mini"

    // Apple
    public static let foundationModels: ModelID = "apple-foundation-models"
}

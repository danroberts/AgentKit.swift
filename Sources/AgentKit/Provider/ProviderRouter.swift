import Foundation

/// Routes LLM requests to concrete providers based on model preference.
///
/// The router conforms to `LLMProvider` itself — agents interact with it
/// transparently, and it resolves the best concrete provider based on
/// the agent's `ModelPreference` and provider availability.
///
/// Usage:
/// ```swift
/// let router = ProviderRouter(providers: [anthropicProvider, foundationModelsProvider])
///     .routing { preference in
///         switch preference {
///         case .cheapest: return [.foundationModels, .anthropic(.haiku, batch: true)]
///         case .creative: return [.anthropic(.sonnet, cacheSystemPrompt: true)]
///         // ...
///         }
///     }
/// ```
public struct ProviderRouter: Sendable {
    private let providers: [String: any LLMProvider]
    private let routingFn: @Sendable (ModelPreference) -> [ProviderRoute]

    public init(
        providers: [NamedProvider],
        routing: @escaping @Sendable (ModelPreference) -> [ProviderRoute] = defaultRouting
    ) {
        self.providers = Dictionary(uniqueKeysWithValues: providers.map { ($0.name, $0.provider) })
        self.routingFn = routing
    }

    /// Add a custom routing function.
    public func routing(_ fn: @escaping @Sendable (ModelPreference) -> [ProviderRoute]) -> ProviderRouter {
        ProviderRouter(
            providers: self.providers.map { NamedProvider(name: $0.key, provider: $0.value) },
            routing: fn
        )
    }

    /// Resolve a provider for the given preference, checking availability.
    public func resolve(for preference: ModelPreference) async -> (any LLMProvider)? {
        let routes = routingFn(preference)
        for route in routes {
            if let provider = providers[route.providerName] {
                if await provider.isAvailable {
                    return provider
                }
            }
        }
        return providers.values.first
    }

    /// Default routing: maps preferences to common provider names.
    public static func defaultRouting(_ preference: ModelPreference) -> [ProviderRoute] {
        switch preference {
        case .cheapest:
            return [.init(providerName: "foundationModels"), .init(providerName: "anthropic")]
        case .balanced:
            return [.init(providerName: "anthropic"), .init(providerName: "openai")]
        case .creative:
            return [.init(providerName: "anthropic"), .init(providerName: "openai")]
        case .best:
            return [.init(providerName: "anthropic"), .init(providerName: "openai")]
        case .specific:
            return [.init(providerName: "anthropic"), .init(providerName: "openai")]
        }
    }
}

// MARK: - LLMProvider Conformance

extension ProviderRouter: LLMProvider {
    public var capabilities: Set<LLMCapability> {
        providers.values.reduce(into: Set<LLMCapability>()) { result, provider in
            result.formUnion(provider.capabilities)
        }
    }

    public var isAvailable: Bool {
        get async {
            for provider in providers.values {
                if await provider.isAvailable { return true }
            }
            return false
        }
    }

    public func complete(_ request: CompletionRequest) async throws -> CompletionResponse {
        let preference = modelIDToPreference(request.model)
        guard let provider = await resolve(for: preference) else {
            throw AgentError.invalidConfiguration("No available provider for preference")
        }
        return try await provider.complete(request)
    }

    public func stream(_ request: CompletionRequest) -> AsyncThrowingStream<StreamChunk, Error> {
        AsyncThrowingStream { continuation in
            Task {
                let preference = modelIDToPreference(request.model)
                guard let provider = await resolve(for: preference) else {
                    continuation.finish(throwing: AgentError.invalidConfiguration("No available provider"))
                    return
                }
                let stream = provider.stream(request)
                do {
                    for try await chunk in stream {
                        continuation.yield(chunk)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
        }
    }

    private func modelIDToPreference(_ model: ModelID) -> ModelPreference {
        .specific(model)
    }
}

// MARK: - Supporting Types

/// A named provider for registration with the router.
public struct NamedProvider: Sendable {
    public let name: String
    public let provider: any LLMProvider

    public init(name: String, provider: any LLMProvider) {
        self.name = name
        self.provider = provider
    }
}

/// A route target specifying a provider and optional configuration.
public struct ProviderRoute: Sendable {
    public let providerName: String
    public let model: ModelID?
    public let batch: Bool
    public let cacheSystemPrompt: Bool

    public init(
        providerName: String,
        model: ModelID? = nil,
        batch: Bool = false,
        cacheSystemPrompt: Bool = false
    ) {
        self.providerName = providerName
        self.model = model
        self.batch = batch
        self.cacheSystemPrompt = cacheSystemPrompt
    }
}

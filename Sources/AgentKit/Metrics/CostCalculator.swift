import Foundation

/// Pricing for a specific model.
public struct ModelPricing: Sendable, Codable {
    public let model: ModelID
    public let inputTokenCostPer1M: Decimal
    public let outputTokenCostPer1M: Decimal
    public let cachedInputTokenCostPer1M: Decimal

    public init(
        model: ModelID,
        inputTokenCostPer1M: Decimal,
        outputTokenCostPer1M: Decimal,
        cachedInputTokenCostPer1M: Decimal = 0
    ) {
        self.model = model
        self.inputTokenCostPer1M = inputTokenCostPer1M
        self.outputTokenCostPer1M = outputTokenCostPer1M
        self.cachedInputTokenCostPer1M = cachedInputTokenCostPer1M
    }
}

/// Calculates estimated cost based on token usage and model pricing.
public struct CostCalculator: Sendable {
    public let pricing: [ModelID: ModelPricing]

    public init(pricing: [ModelPricing]) {
        self.pricing = Dictionary(uniqueKeysWithValues: pricing.map { ($0.model, $0) })
    }

    /// Calculate the cost for a given token usage and model.
    public func cost(for usage: TokenUsage, model: ModelID) -> Decimal? {
        guard let price = pricing[model] else { return nil }
        let uncachedInput = usage.inputTokens - usage.cachedInputTokens
        let inputCost = Decimal(uncachedInput) * price.inputTokenCostPer1M / 1_000_000
        let cachedCost = Decimal(usage.cachedInputTokens) * price.cachedInputTokenCostPer1M / 1_000_000
        let outputCost = Decimal(usage.outputTokens) * price.outputTokenCostPer1M / 1_000_000
        return inputCost + cachedCost + outputCost
    }

    /// A calculator with default pricing for well-known models.
    public static let `default`: CostCalculator = {
        let pricing: [ModelPricing] = [
            ModelPricing(model: ModelID.claude4Sonnet, inputTokenCostPer1M: 3, outputTokenCostPer1M: 15, cachedInputTokenCostPer1M: 0.30),
            ModelPricing(model: ModelID.claude4Haiku, inputTokenCostPer1M: 0.80, outputTokenCostPer1M: 4, cachedInputTokenCostPer1M: 0.08),
            ModelPricing(model: ModelID.gpt4o, inputTokenCostPer1M: 2.50, outputTokenCostPer1M: 10),
            ModelPricing(model: ModelID.gpt4oMini, inputTokenCostPer1M: 0.15, outputTokenCostPer1M: 0.60),
            ModelPricing(model: ModelID.foundationModels, inputTokenCostPer1M: 0, outputTokenCostPer1M: 0),
        ]
        return CostCalculator(pricing: pricing)
    }()
}

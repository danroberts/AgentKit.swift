/// An agent's preference for model quality/cost tradeoff.
///
/// The `ProviderRouter` maps these preferences to concrete providers
/// and model IDs based on the configured routing rules.
public enum ModelPreference: Sendable, Hashable {
    /// Use the cheapest available option (on-device, Haiku batch, etc.)
    case cheapest
    /// Mid-tier — good balance of quality and cost
    case balanced
    /// Higher quality, for creative/nuanced tasks
    case creative
    /// Best available model regardless of cost
    case best
    /// A specific model by ID
    case specific(ModelID)
}

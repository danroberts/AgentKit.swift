/// Spending limits for agent execution.
public enum CostBudget: Sendable, Hashable {
    /// No spending limit.
    case unlimited
    /// Maximum daily spend in cents.
    case daily(cents: Int)
    /// Maximum spend per pipeline run in cents.
    case perRun(cents: Int)
}

import Foundation

/// A condition that must be met for an agent to run.
///
/// Used by the pipeline/scheduler to decide whether to invoke an agent.
public enum RunCondition: Sendable {
    /// Always run.
    case always

    /// Only run if at least `duration` has elapsed since the last run.
    case cooldown(Duration)

    /// Run only if the async predicate returns true.
    case when(@Sendable (AgentContext) async throws -> Bool)
}

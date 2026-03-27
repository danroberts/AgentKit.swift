import AgentKit
import Testing

/// Assert that an `AgentResult` is a `.finalOutput` containing specific text.
public func assertFinalOutput(
    _ result: AgentResult,
    contains text: String,
    sourceLocation: SourceLocation = #_sourceLocation
) {
    guard case .finalOutput(let message, _) = result else {
        Issue.record("Expected .finalOutput but got \(result)", sourceLocation: sourceLocation)
        return
    }
    #expect(
        message.text.contains(text),
        "Expected output to contain '\(text)' but got '\(message.text)'",
        sourceLocation: sourceLocation
    )
}

/// Assert that an `AgentResult` is a `.finalOutput` and return the message.
public func extractFinalOutput(
    _ result: AgentResult,
    sourceLocation: SourceLocation = #_sourceLocation
) -> (Message, RunMetrics)? {
    guard case .finalOutput(let message, let metrics) = result else {
        Issue.record("Expected .finalOutput but got \(result)", sourceLocation: sourceLocation)
        return nil
    }
    return (message, metrics)
}

/// Assert that metrics match expected values.
public func assertMetrics(
    _ metrics: RunMetrics,
    stepCount: Int? = nil,
    minTokens: Int? = nil,
    sourceLocation: SourceLocation = #_sourceLocation
) {
    if let expected = stepCount {
        #expect(
            metrics.stepCount == expected,
            "Expected \(expected) steps but got \(metrics.stepCount)",
            sourceLocation: sourceLocation
        )
    }
    if let minTokens {
        #expect(
            metrics.tokenCount >= minTokens,
            "Expected at least \(minTokens) tokens but got \(metrics.tokenCount)",
            sourceLocation: sourceLocation
        )
    }
}

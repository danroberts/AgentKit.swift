/// Result builder for constructing pipeline steps.
@resultBuilder
public struct PipelineBuilder {
    public static func buildBlock(_ components: any PipelineComponent...) -> [PipelineStep] {
        components.map(\.pipelineStep)
    }

    public static func buildOptional(_ component: [PipelineStep]?) -> [PipelineStep] {
        component ?? []
    }

    public static func buildEither(first component: [PipelineStep]) -> [PipelineStep] {
        component
    }

    public static func buildEither(second component: [PipelineStep]) -> [PipelineStep] {
        component
    }

    public static func buildArray(_ components: [[PipelineStep]]) -> [PipelineStep] {
        components.flatMap { $0 }
    }
}

/// Protocol that pipeline DSL types conform to for result builder support.
public protocol PipelineComponent: Sendable {
    var pipelineStep: PipelineStep { get }
}

extension Step: PipelineComponent {
    public var pipelineStep: PipelineStep { step }
}

extension Parallel: PipelineComponent {
    public var pipelineStep: PipelineStep { step }
}

extension Progressive: PipelineComponent {
    public var pipelineStep: PipelineStep { step }
}
